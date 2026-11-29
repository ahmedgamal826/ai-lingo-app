import '../models/dashboard_models.dart';

enum DashboardStatus { initial, loading, success, failure }

class DashboardState {
  const DashboardState({
    this.status = DashboardStatus.initial,
    this.data,
    this.errorMessage,
  });

  final DashboardStatus status;
  final DashboardData? data;
  final String? errorMessage;
}