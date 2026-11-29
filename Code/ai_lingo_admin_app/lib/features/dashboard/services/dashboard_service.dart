import '../models/dashboard_models.dart';

/// Everything the dashboard needs from the data layer.
///
/// Today: [LocalDashboardService] (SharedPreferences).
/// Later: an API implementation, swapped in `dashboard_view.dart`.
abstract class DashboardService {
  Future<DashboardData> load();

  Future<void> save(DashboardData data);

  /// Adds an activity at the top of "Recent activities".
  Future<void> addActivity(DashboardActivity activity);
}