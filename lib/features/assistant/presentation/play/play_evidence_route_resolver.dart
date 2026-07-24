import '../../../../app/router/app_router.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';

/// FEATURE-015 — presentation-only mapping from typed link intents to AppRoutes.
///
/// Domain never imports this file.
class PlayEvidenceRouteResolver {
  const PlayEvidenceRouteResolver();

  /// Returns a read-only AppRoutes path, or null when the intent is absent/invalid.
  String? resolve(PlayEvidenceLinkIntent? intent) {
    if (intent == null) return null;
    if (!isValidPlayEvidenceEntityId(intent.entityId)) return null;
    final id = intent.entityId;
    return switch (intent.kind) {
      PlayEvidenceAllowedEntityKind.client => AppRoutes.clientsDetail(id),
      PlayEvidenceAllowedEntityKind.quote => AppRoutes.quotesDetail(id),
      PlayEvidenceAllowedEntityKind.agendaBlock => AppRoutes.agendaDetail(id),
      PlayEvidenceAllowedEntityKind.equipment => AppRoutes.equipmentDetail(id),
      PlayEvidenceAllowedEntityKind.contract => AppRoutes.contractDetail(id),
      PlayEvidenceAllowedEntityKind.invoice => AppRoutes.invoiceDetail(id),
    };
  }
}
