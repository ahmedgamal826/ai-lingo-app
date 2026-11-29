import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dashboard_models.dart';
import 'dashboard_service.dart';

/// Stores the dashboard data as one JSON string in SharedPreferences.
///
/// Other features can log an activity without touching the dashboard:
/// `await LocalDashboardService().addActivity(DashboardActivity(...))`
class LocalDashboardService implements DashboardService {
  static const String _key = 'dashboard_data_v1';
  static const int maxActivities = 20;

  @override
  Future<DashboardData> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        return DashboardData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // Corrupted value: fall through and start again from the defaults.
      }
    }
    final seed = DashboardData.initial();
    await prefs.setString(_key, jsonEncode(seed.toJson()));
    return seed;
  }

  @override
  Future<void> save(DashboardData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data.toJson()));
  }

  @override
  Future<void> addActivity(DashboardActivity activity) async {
    final data = await load();
    final stamped = activity.createdAt == 0
        ? DashboardActivity(
      title: activity.title,
      subtitle: activity.subtitle,
      iconName: activity.iconName,
      type: activity.type,
      targetId: activity.targetId,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    )
        : activity;
    final list = [stamped, ...data.activities].take(maxActivities).toList();
    await save(data.copyWith(activities: list));
  }
}