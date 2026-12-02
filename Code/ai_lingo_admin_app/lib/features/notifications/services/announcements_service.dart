import '../models/announcement_models.dart';

/// Data contract used by the Broadcast feature.
abstract class AnnouncementsService {
  /// Returns sent announcements, newest first.
  Future<List<Announcement>> getAnnouncements();

  /// Publishes an announcement for all learners in Firestore.
  Future<Announcement> send({
    required String title,
    required String message,
    required String category,
    required String priority,
  });
}
