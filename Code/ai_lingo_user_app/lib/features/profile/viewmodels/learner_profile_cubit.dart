import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../progress/services/learner_progress_service.dart';
import '../services/profile_storge.dart';
import 'learner_profile_state.dart';

class LearnerProfileCubit extends Cubit<LearnerProfileState> {
  LearnerProfileCubit({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        super(const LearnerProfileState()) {
    loadIdentity();
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  /// Loads the signed-in learner name from local cache, then Auth/Firestore.
  Future<void> loadIdentity() async {
    var name = '';
    var email = '';
    var level = state.profile.level;

    try {
      final cached = await ProfileStorage.getUser();
      if (cached != null) {
        name = cached.name.trim();
        email = cached.email.trim();
        final cachedLevel = cached.level?.trim();
        if (cachedLevel != null && cachedLevel.isNotEmpty) {
          level = cachedLevel;
        }
      }
    } catch (_) {
      // Local cache is optional; Auth/Firestore can still resolve identity.
    }

    try {
      final authUser = _auth.currentUser;
      if (authUser != null) {
        final displayName = authUser.displayName?.trim() ?? '';
        if (name.isEmpty && displayName.isNotEmpty) {
          name = displayName;
        }
        final authEmail = authUser.email?.trim() ?? '';
        if (email.isEmpty && authEmail.isNotEmpty) {
          email = authEmail;
        }

        try {
          final doc =
              await _firestore.collection('users').doc(authUser.uid).get();
          if (doc.exists) {
            final data = doc.data() ?? {};
            final firestoreName = (data['name'] as String?)?.trim() ?? '';
            if (firestoreName.isNotEmpty) {
              name = firestoreName;
            }
            final firestoreEmail = (data['email'] as String?)?.trim() ?? '';
            if (firestoreEmail.isNotEmpty) {
              email = firestoreEmail;
            }
            final firestoreLevel = (data['level'] as String?)?.trim() ?? '';
            if (firestoreLevel.isNotEmpty) {
              level = firestoreLevel;
            }
          }
        } catch (_) {
          // Keep Auth / cache values when Firestore is unreachable.
        }
      }
    } catch (_) {
      // Firebase may be unavailable in widget tests / offline startup.
    }

    if (isClosed) return;

    final resolvedName = name.isEmpty ? 'Learner' : name;
    emit(
      state.copyWith(
        profile: state.profile.copyWith(
          fullName: resolvedName,
          email: email.isEmpty ? state.profile.email : email,
          avatarInitials: initialsFor(resolvedName),
          level: level,
        ),
      ),
    );
  }

  void updateName(String value) {
    final trimmed = value.trim();
    final resolved = trimmed.isEmpty ? 'Learner' : trimmed;
    _updateProfile(
      fullName: resolved,
      avatarInitials: initialsFor(resolved),
    );
  }

  void updateEmail(String value) => _updateProfile(email: value);
  void updateUniversity(String value) => _updateProfile(university: value);
  void updateLanguage(String value) => _updateProfile(language: value);
  void updateStudyGoal(String value) => _updateProfile(studyGoal: value);
  void updateDailyGoal(String value) {
    _updateProfile(dailyGoal: value);
    LearnerProgressService.instance.applyDailyGoalLabel(value);
  }

  void toggleDailyReminder(bool value) => emit(
        state.copyWith(
          profile: state.profile.copyWith(dailyReminderEnabled: value),
        ),
      );

  void updateDailyReminderTime(String value) => emit(
        state.copyWith(
          profile: state.profile.copyWith(dailyReminderTime: value),
        ),
      );

  void _updateProfile({
    String? fullName,
    String? email,
    String? university,
    String? language,
    String? studyGoal,
    String? dailyGoal,
    String? avatarInitials,
  }) {
    emit(
      state.copyWith(
        profile: state.profile.copyWith(
          fullName: fullName,
          email: email,
          university: university,
          language: language,
          studyGoal: studyGoal,
          dailyGoal: dailyGoal,
          avatarInitials: avatarInitials,
        ),
      ),
    );
  }

  void toggleTopic(String topic) {
    final topics = [...state.profile.topics];
    topics.contains(topic) ? topics.remove(topic) : topics.add(topic);
    _updateProfileTopics(topics);
  }

  void _updateProfileTopics(List<String> topics) {
    emit(state.copyWith(profile: state.profile.copyWith(topics: topics)));
  }

  void toggleNotifications(bool value) => emit(
        state.copyWith(
          profile: state.profile.copyWith(notificationsEnabled: value),
        ),
      );

  void toggleWeeklyReport(bool value) => emit(
        state.copyWith(
          profile: state.profile.copyWith(weeklyReportEnabled: value),
        ),
      );

  void toggleEmailUpdates(bool value) => emit(
        state.copyWith(
          profile: state.profile.copyWith(emailUpdatesEnabled: value),
        ),
      );

  void saveProfile() =>
      emit(state.copyWith(message: 'Profile changes saved successfully.'));

  void setComplaintTitle(String value) =>
      emit(state.copyWith(complaintTitle: value));

  void setComplaintCategory(String value) =>
      emit(state.copyWith(complaintCategory: value));

  void setComplaintDescription(String value) =>
      emit(state.copyWith(complaintDescription: value));

  void submitComplaint() {
    if (state.complaintTitle.trim().isEmpty ||
        state.complaintDescription.trim().isEmpty) {
      emit(
        state.copyWith(
          complaintSubmitted: false,
          message: 'Please complete the title and description.',
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        complaintSubmitted: true,
        message: 'Complaint submitted.',
      ),
    );
  }

  void markNotificationsRead() =>
      emit(state.copyWith(notificationsRead: true));

  void clearMessage() => emit(state.copyWith(clearMessage: true));

  Future<void> logout() async {
    await ProfileStorage.clear();
    LearnerProgressService.instance.clear();
    emit(state.copyWith(message: 'You have been logged out.'));
  }

  static String initialsFor(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'L';
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }
}
