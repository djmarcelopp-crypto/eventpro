/// FEATURE-011 — entity kinds held in session-only context memory.
enum ContextEntityKind {
  event('Evento'),
  client('Cliente'),
  proposal('Proposta'),
  team('Equipe'),
  subject('Assunto'),
  other('Outro');

  const ContextEntityKind(this.labelPt);

  final String labelPt;
}
