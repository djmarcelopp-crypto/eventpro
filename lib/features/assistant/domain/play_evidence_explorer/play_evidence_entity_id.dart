/// FEATURE-015 — strict entity id validation for link intents.
///
/// Rejects path/query/fragment characters and `|`.
/// Allows alphanumerics and `._-` only.
bool isValidPlayEvidenceEntityId(String id) {
  if (id.isEmpty) return false;
  if (id.contains('..')) return false;
  if (id.contains('/')) return false;
  if (id.contains(r'\')) return false;
  if (id.contains('?')) return false;
  if (id.contains('#')) return false;
  if (id.contains('%')) return false;
  if (id.contains(' ')) return false;
  if (id.contains('|')) return false;
  return RegExp(r'^[A-Za-z0-9._\-]+$').hasMatch(id);
}
