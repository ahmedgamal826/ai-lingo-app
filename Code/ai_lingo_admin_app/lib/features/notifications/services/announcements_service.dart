import '../models/announcement_models.dart';

/// Everything the Broadcast feature needs from the data layer.
///
/// Today: [LocalAnnouncementsService] (SharedPreferences).
/// Later: an API implementation, swapped in the broadcast screens.
abstract class AnnouncementsService {
  /// Sent announcements, newest first.
  Future<List<Announcement>> getAnnouncements();

  /// Stores a new announcement as sent now, and returns it.
  Future<Announcement> send({
    required String title,
    required String message,
    required String category,
    required String priority,
    required int recipients,
  });
}