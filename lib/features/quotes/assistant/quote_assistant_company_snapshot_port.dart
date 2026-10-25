import '../../settings/data/repositories/company_profile_repository.dart';
import '../utils/quote_new_draft_company_snapshot_coordinator.dart';

/// Port used by [QuoteAssistantWriteAdapter] to freeze — and, on failure, to
/// release — the issuer ("empresa emissora") snapshot of a draft it creates.
///
/// The adapter must not know how the snapshot is produced: it only asks for it
/// before persisting and releases the copied logo asset when the draft is not
/// kept. The production implementation reads the configured company profile and
/// reuses [QuoteNewDraftCompanySnapshotCoordinator], which is the exact same
/// capture used by the "Novo orçamento" screen — so an assistant-created draft
/// is as PDF-eligible as one created by hand.
abstract class AssistantQuoteCompanySnapshotPort {
  /// Freezes the issuer for the draft identified by [quoteId].
  ///
  /// A result with `snapshot == null` is a legitimate, explicit state: there is
  /// no company profile configured, so nothing is frozen. The draft is then
  /// persisted without an issuer and the PDF stays blocked with the standard
  /// message — no fiscal data is ever invented.
  ///
  /// Throwing is treated as a real failure by the adapter: the draft is not
  /// created, so a PDF-blocked quote is never silently born.
  Future<QuoteNewDraftCompanySnapshotResult> capture({
    required String quoteId,
    required DateTime timestamp,
  });

  /// Releases the logo asset copied by [capture], if any.
  ///
  /// Called when the draft was not persisted (or was an idempotent replay of an
  /// already frozen draft), so no orphaned asset is left behind.
  Future<void> rollback(QuoteNewDraftCompanySnapshotResult? captured);
}

/// Production [AssistantQuoteCompanySnapshotPort].
///
/// Reads the current [CompanyProfileRepository] and delegates the freeze to the
/// shared [QuoteNewDraftCompanySnapshotCoordinator] — same builder, same logo
/// copy rules, same single timestamp for image and `capturedAt`.
///
/// It never creates or edits a company profile: with no profile configured the
/// snapshot is simply `null`.
class QuoteAssistantCompanySnapshotResolver
    implements AssistantQuoteCompanySnapshotPort {
  const QuoteAssistantCompanySnapshotResolver({
    required this.profiles,
    required this.coordinator,
  });

  final CompanyProfileRepository profiles;
  final QuoteNewDraftCompanySnapshotCoordinator coordinator;

  @override
  Future<QuoteNewDraftCompanySnapshotResult> capture({
    required String quoteId,
    required DateTime timestamp,
  }) async {
    final profile = await profiles.get();
    return coordinator.build(
      profile: profile,
      quoteId: quoteId,
      timestamp: timestamp,
    );
  }

  @override
  Future<void> rollback(QuoteNewDraftCompanySnapshotResult? captured) {
    return coordinator.rollbackCopiedLogo(captured?.copiedLogoReference);
  }
}
