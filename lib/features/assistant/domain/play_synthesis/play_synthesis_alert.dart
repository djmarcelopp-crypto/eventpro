/// C4 — alert surfaced in the reply (priority/risk/pending derived from facts).
class PlaySynthesisAlert {
  const PlaySynthesisAlert({
    required this.id,
    required this.severityLabel,
    required this.message,
  });

  final String id;
  final String severityLabel;
  final String message;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'severityLabel': severityLabel,
    'messageLength': message.length,
  };
}
