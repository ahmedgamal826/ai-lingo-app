import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/dashboard_models.dart';
import 'dashboard_service.dart';
import 'local_dashboard_service.dart';

/// Real statistics from Firestore (users count, new users this week).
///
/// Activities and pending complaints still come from [LocalDashboardService]
/// because complaints are not in Firestore yet.
class FirestoreDashboardService implements DashboardService {
  FirestoreDashboardService({
    FirebaseFirestore? firestore,
    DashboardService? local,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _local = local ?? LocalDashboardService();

  final FirebaseFirestore _db;
  final DashboardService _local;

  @override
  Future<DashboardData> load() async {
    final base = await _local.load();

    var totalUsers = base.totalUsers;
    var newUsers = base.newUsersThisWeek;
    try {
      final users = _db.collection('users').where('role', isEqualTo: 'user');

      final total = await users.count().get();
      totalUsers = total.count ?? 0;

      final weekAgo = Timestamp.fromDate(
        DateTime.now().subtract(const Duration(days: 7)),
      );
      final recent = await users
          .where('createdAt', isGreaterThanOrEqualTo: weekAgo)
          .count()
          .get();
      newUsers = recent.count ?? 0;
    } catch (_) {
      // Keep the local values if Firestore is unreachable.
    }

    return base.copyWith(
      totalUsers: totalUsers,
      newUsersThisWeek: newUsers,
      // No lastActiveAt field yet, so "active" cannot be measured.
      // Capped so engagement never exceeds 100%.
      activeUsers: base.activeUsers > totalUsers ? totalUsers : base.activeUsers,
    );
  }

  @override
  Future<void> save(DashboardData data) => _local.save(data);

  @override
  Future<void> addActivity(DashboardActivity activity) =>
      _local.addActivity(activity);
}