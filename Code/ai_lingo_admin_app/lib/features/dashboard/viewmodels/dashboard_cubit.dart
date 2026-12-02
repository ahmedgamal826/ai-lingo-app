import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/dashboard_models.dart';
import '../services/dashboard_service.dart';
import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(this._service) : super(const DashboardState());

  final DashboardService _service;

  /// [silent] reloads without showing the loading spinner again.
  Future<void> load({bool silent = false}) async {
    if (!silent || state.data == null) {
      emit(const DashboardState(status: DashboardStatus.loading));
    }
    try {
      final data = await _service.load();
      if (isClosed) return;
      emit(DashboardState(status: DashboardStatus.success, data: data));
    } catch (error, stack) {
      debugPrint('DashboardCubit.load failed: $error');
      debugPrintStack(stackTrace: stack);
      if (isClosed) return;
      emit(
        DashboardState(
          status: DashboardStatus.failure,
          data: state.data,
          errorMessage: 'Could not load the dashboard.',
        ),
      );
    }
  }

  Future<void> addActivity(DashboardActivity activity) async {
    await _service.addActivity(activity);
    await load(silent: true);
  }

  Future<void> updateData(DashboardData data) async {
    await _service.save(data);
    await load(silent: true);
  }
}