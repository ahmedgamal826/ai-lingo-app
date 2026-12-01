import 'package:flutter_bloc/flutter_bloc.dart';
import '../services/user_complaints_service.dart';

class UserComplaintsState {
  const UserComplaintsState({this.isSubmitting = false, this.lastSubmittedId, this.errorMessage});
  final bool isSubmitting;
  final String? lastSubmittedId;
  final String? errorMessage;
}

class UserComplaintsCubit extends Cubit<UserComplaintsState> {
  UserComplaintsCubit({UserComplaintsService? service})
      : _service = service ?? UserComplaintsService(), super(const UserComplaintsState());
  final UserComplaintsService _service;
  Stream<List<UserComplaint>> watchMine() => _service.watchMine();
  Stream<UserComplaint?> watchById(String id) => _service.watchById(id);

  Future<String?> submit({required String title, required String category, required String description}) async {
    if (state.isSubmitting) return null;
    if (title.trim().isEmpty || description.trim().isEmpty) {
      emit(const UserComplaintsState(errorMessage: 'Please complete the title and description.'));
      return null;
    }
    emit(const UserComplaintsState(isSubmitting: true));
    try {
      final id = await _service.submit(title: title, category: category, description: description);
      if (isClosed) return id;
      emit(UserComplaintsState(lastSubmittedId: id));
      return id;
    } catch (e) {
      if (!isClosed) emit(UserComplaintsState(errorMessage: e.toString()));
      return null;
    }
  }
}
