import '../data/services/team_image_storage_service.dart';
import '../models/team_member.dart';
import '../providers/team_member_provider.dart';

/// Coordinates permanent team member deletion with physical photo cleanup.
///
/// Mirrors the Equipment deletion coordinator: the domain row is deleted first;
/// the committed photo (if any) is removed from local storage afterwards. A
/// storage failure never fails the deletion — it silently warns instead.
abstract class TeamMemberDeletionCoordinator {
  static Future<void> deletePermanently({
    required String memberId,
    required TeamMemberNotifier notifier,
    required TeamImageStorageService imageStorage,
  }) async {
    final member = notifier.findById(memberId);
    final photoReference = member?.photoReference;

    final result = await notifier.deleteMember(memberId);
    if (!result.isDeleted || photoReference == null) {
      return;
    }

    try {
      await imageStorage.deleteCommitted(photoReference);
    } catch (_) {
      // Photo cleanup is best-effort; deletion already succeeded.
    }
  }

  static Future<void> deletePermanentlyWith(
    TeamMember member, {
    required Future<void> Function(String id) deleteRow,
    required TeamImageStorageService imageStorage,
  }) async {
    await deleteRow(member.id);

    final photoReference = member.photoReference;
    if (photoReference == null) {
      return;
    }

    try {
      await imageStorage.deleteCommitted(photoReference);
    } catch (_) {
      // Photo cleanup is best-effort; deletion already succeeded.
    }
  }
}
