import '../models/announcement_models.dart';

enum AnnouncementStatus { initial, sending, success, failure }

class AnnouncementsState {
  const AnnouncementsState({
    this.status = AnnouncementStatus.initial,
    this.announcement,
    this.errorMessage,
  });

  final AnnouncementStatus status;
  final Announcement? announcement;
  final String? errorMessage;

  bool get isSending => status == AnnouncementStatus.sending;
}
