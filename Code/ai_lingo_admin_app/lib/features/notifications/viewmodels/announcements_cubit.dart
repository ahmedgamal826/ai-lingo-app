import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/announcement_models.dart';
import '../services/announcements_service.dart';
import 'announcements_state.dart';

class AnnouncementsCubit extends Cubit<AnnouncementsState> {
  AnnouncementsCubit(this._service) : super(const AnnouncementsState());

  final AnnouncementsService _service;

  void reset() => emit(const AnnouncementsState());

  Future<Announcement?> send({
    required String title,
    required String message,
    required String category,
    required String priority,
  }) async {
    if (state.isSending) return null;

    emit(const AnnouncementsState(status: AnnouncementStatus.sending));
    try {
      final announcement = await _service.send(
        title: title,
        message: message,
        category: category,
        priority: priority,
      );
      emit(AnnouncementsState(
        status: AnnouncementStatus.success,
        announcement: announcement,
      ));
      return announcement;
    } on FirebaseException catch (error) {
      final message = switch (error.code) {
        'permission-denied' =>
          'Firebase denied this operation. Check the Firestore security rules.',
        'unauthenticated' => 'Please sign in again as an admin.',
        'unavailable' => 'No connection to Firebase. Check your internet.',
        _ => error.message ?? 'Could not publish the announcement.',
      };
      emit(AnnouncementsState(
        status: AnnouncementStatus.failure,
        errorMessage: message,
      ));
      return null;
    } catch (error) {
      emit(AnnouncementsState(
        status: AnnouncementStatus.failure,
        errorMessage: error.toString().replaceFirst('Bad state: ', ''),
      ));
      return null;
    }
  }
}
