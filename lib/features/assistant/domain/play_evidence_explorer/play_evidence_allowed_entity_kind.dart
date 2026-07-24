/// FEATURE-015 — closed allowlist of navigable entity kinds (domain only).
///
/// Presentation maps these to concrete routes — the domain never builds paths.
enum PlayEvidenceAllowedEntityKind {
  client,
  quote,
  agendaBlock,
  equipment,
  contract,
  invoice;

  String get id => name;
}
