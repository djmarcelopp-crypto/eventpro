import 'play_turn_integrity_severity.dart';

/// FEATURE-020 — closed issue catalog (22 codes).
///
/// 17 error-only + 5 warning-only (`*UpstreamLimitation`).
enum PlayTurnIntegrityIssueCode {
  // --- 17 errors ---
  evidenceMessageMismatch,
  linkCoverageMessageMismatch,
  decisionBriefMessageMismatch,
  guidedFollowUpsMessageMismatch,
  continuationPlayMessageMismatch,
  continuationUserMessageMismatch,
  evidenceCorrelationMismatch,
  linkCoverageCorrelationMismatch,
  decisionBriefCorrelationMismatch,
  guidedFollowUpsCorrelationMismatch,
  continuationCorrelationMismatch,
  evidencePayloadMismatch,
  linkCoveragePayloadMismatch,
  decisionBriefPayloadMismatch,
  guidedFollowUpsPayloadMismatch,
  continuationPayloadMismatch,
  orphanExactEvidenceLink,
  // --- 5 warnings ---
  evidenceUpstreamLimitation,
  linkCoverageUpstreamLimitation,
  decisionBriefUpstreamLimitation,
  guidedFollowUpsUpstreamLimitation,
  continuationUpstreamLimitation;

  PlayTurnIntegritySeverity get severity {
    switch (this) {
      case PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation:
      case PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation:
      case PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation:
      case PlayTurnIntegrityIssueCode.guidedFollowUpsUpstreamLimitation:
      case PlayTurnIntegrityIssueCode.continuationUpstreamLimitation:
        return PlayTurnIntegritySeverity.warning;
      default:
        return PlayTurnIntegritySeverity.error;
    }
  }

  String get labelPt => switch (this) {
    PlayTurnIntegrityIssueCode.evidenceMessageMismatch =>
      'Mensagem da evidência divergente do turno',
    PlayTurnIntegrityIssueCode.linkCoverageMessageMismatch =>
      'Mensagem da cobertura de fontes divergente do turno',
    PlayTurnIntegrityIssueCode.decisionBriefMessageMismatch =>
      'Mensagem do Decision Brief divergente do turno',
    PlayTurnIntegrityIssueCode.guidedFollowUpsMessageMismatch =>
      'Mensagem dos follow-ups divergente do turno',
    PlayTurnIntegrityIssueCode.continuationPlayMessageMismatch =>
      'Continuidade aponta para PLAY divergente',
    PlayTurnIntegrityIssueCode.continuationUserMessageMismatch =>
      'Continuidade aponta para usuário divergente',
    PlayTurnIntegrityIssueCode.evidenceCorrelationMismatch =>
      'CorrelationId da evidência conflita com o turno',
    PlayTurnIntegrityIssueCode.linkCoverageCorrelationMismatch =>
      'CorrelationId da cobertura conflita com o turno',
    PlayTurnIntegrityIssueCode.decisionBriefCorrelationMismatch =>
      'CorrelationId do brief conflita com o turno',
    PlayTurnIntegrityIssueCode.guidedFollowUpsCorrelationMismatch =>
      'CorrelationId dos follow-ups conflita com o turno',
    PlayTurnIntegrityIssueCode.continuationCorrelationMismatch =>
      'CorrelationId da continuidade conflita com o turno',
    PlayTurnIntegrityIssueCode.evidencePayloadMismatch =>
      'Status da evidência incompatível com o payload',
    PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch =>
      'Status da cobertura incompatível com o payload',
    PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch =>
      'Status do brief incompatível com o payload',
    PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch =>
      'Status dos follow-ups incompatível com o payload',
    PlayTurnIntegrityIssueCode.continuationPayloadMismatch =>
      'Status da continuidade incompatível com o payload',
    PlayTurnIntegrityIssueCode.orphanExactEvidenceLink =>
      'Link exact sem evidência correspondente',
    PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation =>
      'Evidência com limitação estrutural a montante',
    PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation =>
      'Cobertura de fontes com limitação estrutural a montante',
    PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation =>
      'Decision Brief com limitação estrutural a montante',
    PlayTurnIntegrityIssueCode.guidedFollowUpsUpstreamLimitation =>
      'Follow-ups com limitação estrutural a montante',
    PlayTurnIntegrityIssueCode.continuationUpstreamLimitation =>
      'Continuidade com limitação estrutural a montante',
  };
}
