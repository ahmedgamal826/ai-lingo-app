import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../dashboard/models/dashboard_models.dart';
import '../../dashboard/services/local_dashboard_service.dart';
import '../models/complaint_models.dart';
import 'complaints_service.dart';
import 'mock_complaints_service.dart';

/// Stores the complaints (with the admin replies and statuses) as one JSON
/// string in SharedPreferences. The first run starts from the sample data of
/// [MockComplaintsService]. Every operation runs one after the other.
///
/// After a reply, the dashboard's "Pending Complaints" is updated and the
/// reply is logged in "Recent activities".
class LocalComplaintsService implements ComplaintsService {
  LocalComplaintsService._();

  static final LocalComplaintsService instance = LocalComplaintsService._();

  factory LocalComplaintsService() => instance;

  static const String _key = 'complaints_v1';
  static const Duration latency = Duration(milliseconds: 200);

  bool _synced = false;
  Future<void> _queue = Future<void>.value();

  Future<T> _run<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  // ------------------------------------------------------------- storage

  Future<List<ComplaintItem>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        return [
          for (final item in jsonDecode(raw) as List)
            _fromJson(item as Map<String, dynamic>),
        ];
      } catch (_) {
        // Corrupted value: start again from the sample data.
      }
    }
    final seed = await MockComplaintsService.instance
        .fetchComplaints(
      const ComplaintsQuery(
        statusTab: ComplaintStatusTab.all,
        category: null,
        sort: ComplaintSort.newestFirst,
        searchQuery: '',
        offset: 0,
        limit: 1000,
      ),
    )
        .then((page) => page.items);
    await _write(seed);
    return seed;
  }

  Future<void> _write(List<ComplaintItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final c in items) _toJson(c)]),
    );
  }

  static Map<String, dynamic> _toJson(ComplaintItem c) => {
    'id': c.id,
    'learnerName': c.learnerName,
    'learnerEmail': c.learnerEmail,
    'initials': c.initials,
    'title': c.title,
    'description': c.description,
    'message': c.message,
    'status': c.status.name,
    'category': c.category,
    'categoryLabel': c.categoryLabel,
    'submittedAt': c.submittedAt.millisecondsSinceEpoch,
    'adminReply': c.adminReply,
    'resourceLabel': c.relatedResource?.label,
    'resourceScore': c.relatedResource?.scoreLabel,
    'resourceCanOpen': c.relatedResource?.canOpen ?? false,
  };

  static ComplaintItem _fromJson(Map<String, dynamic> j) {
    final label = j['resourceLabel'] as String?;
    return ComplaintItem(
      id: j['id'] as String? ?? '',
      learnerName: j['learnerName'] as String? ?? '',
      learnerEmail: j['learnerEmail'] as String? ?? '',
      initials: j['initials'] as String? ?? '',
      title: j['title'] as String? ?? '',
      description: j['description'] as String? ?? '',
      message: j['message'] as String? ?? '',
      status: ComplaintStatus.values.firstWhere(
            (s) => s.name == j['status'],
        orElse: () => ComplaintStatus.pending,
      ),
      category: j['category'] as String? ?? '',
      categoryLabel: j['categoryLabel'] as String? ?? '',
      submittedAt: DateTime.fromMillisecondsSinceEpoch(
        (j['submittedAt'] as num?)?.toInt() ?? 0,
      ),
      adminReply: j['adminReply'] as String?,
      relatedResource: label == null
          ? null
          : ComplaintRelatedResource(
        label: label,
        scoreLabel: j['resourceScore'] as String?,
        canOpen: j['resourceCanOpen'] as bool? ?? false,
      ),
    );
  }

  // ----------------------------------------------------------- dashboard

  static int _pending(List<ComplaintItem> items) =>
      items.where((i) => i.status == ComplaintStatus.pending).length;

  /// Writes the real pending count to the dashboard. Never throws.
  Future<void> _syncDashboard(List<ComplaintItem> items) async {
    try {
      final service = LocalDashboardService();
      final data = await service.load();
      final pending = _pending(items);
      if (data.pendingComplaints != pending) {
        await service.save(data.copyWith(pendingComplaints: pending));
      }
    } catch (_) {}
  }

  // ----------------------------------------------------------------- API

  @override
  Future<List<String>> fetchCategories() {
    return _run(() async {
      await Future<void>.delayed(latency);
      final items = await _read();
      if (!_synced) {
        _synced = true;
        await _syncDashboard(items);
      }
      return items.map((e) => e.category).toSet().toList()..sort();
    });
  }

  @override
  Future<ComplaintsPage> fetchComplaints(ComplaintsQuery query) {
    return _run(() async {
      await Future<void>.delayed(latency);
      final all = await _read();
      var filtered = List<ComplaintItem>.from(all);

      switch (query.statusTab) {
        case ComplaintStatusTab.all:
          break;
        case ComplaintStatusTab.pending:
          filtered = filtered
              .where((i) => i.status == ComplaintStatus.pending)
              .toList();
        case ComplaintStatusTab.resolved:
          filtered = filtered
              .where((i) => i.status == ComplaintStatus.resolved)
              .toList();
      }

      if (query.category != null && query.category!.isNotEmpty) {
        filtered = filtered.where((i) => i.category == query.category).toList();
      }

      final search = query.searchQuery.trim().toLowerCase();
      if (search.isNotEmpty) {
        filtered = filtered.where((i) {
          return i.learnerName.toLowerCase().contains(search) ||
              i.title.toLowerCase().contains(search) ||
              i.id.toLowerCase().contains(search) ||
              i.description.toLowerCase().contains(search);
        }).toList();
      }

      filtered.sort((a, b) {
        final cmp = a.submittedAt.compareTo(b.submittedAt);
        return query.sort == ComplaintSort.newestFirst ? -cmp : cmp;
      });

      final start = query.offset.clamp(0, filtered.length);
      final end = (query.offset + query.limit).clamp(0, filtered.length);

      return ComplaintsPage(
        items: filtered.sublist(start, end),
        filteredTotal: filtered.length,
        allCount: all.length,
        pendingCount: _pending(all),
        resolvedCount: all
            .where((i) => i.status == ComplaintStatus.resolved)
            .length,
        hasMore: end < filtered.length,
      );
    });
  }

  @override
  Future<ComplaintItem> fetchComplaintById(String id) {
    return _run(() async {
      await Future<void>.delayed(latency);
      final items = await _read();
      final match = items.where((i) => i.id == id);
      if (match.isEmpty) throw StateError('Complaint $id was not found.');
      return match.first;
    });
  }

  @override
  Future<void> updateStatus(String complaintId, ComplaintStatus status) {
    return _run(() async {
      final items = await _read();
      final index = items.indexWhere((item) => item.id == complaintId);
      if (index < 0) throw StateError('Complaint $complaintId was not found.');
      items[index] = items[index].copyWith(status: status);
      await _write(items);
      await _syncDashboard(items);
    });
  }

  @override
  Future<ComplaintItem> submitReply(ComplaintReplyRequest request) {
    return _run(() async {
      await Future<void>.delayed(latency);
      final items = await _read();
      final index = items.indexWhere((i) => i.id == request.complaintId);
      if (index < 0) {
        throw StateError('Complaint ${request.complaintId} was not found.');
      }

      final reply = request.reply.trim();
      final updated = items[index].copyWith(
        status: request.status,
        adminReply: reply,
        description: reply.length > 90 ? '${reply.substring(0, 87)}...' : reply,
      );
      items[index] = updated;
      await _write(items);

      await _syncDashboard(items);
      try {
        await LocalDashboardService().addActivity(
          DashboardActivity(
            title: 'Reply sent to ${updated.learnerName}',
            subtitle: '${updated.idLabel} · ${updated.statusLabel}',
            iconName: 'message-square-warning',
            type: DashboardActivity.typeComplaint,
          ),
        );
      } catch (_) {}

      return updated;
    });
  }
}