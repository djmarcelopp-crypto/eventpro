/// Defines the available commercial proposal models in OPPER PRO.
///
/// Each model represents a distinct strategic presentation for a client,
/// varying in length, formal language and reader commitment. The user
/// chooses a model before the proposal PDF is generated.
enum ProposalTemplate {
  essential(
    name: 'Essencial',
    pages: '2 páginas',
    description: 'Ideal para envio rápido e aprovação ágil.',
    // ignore: unused_field
    essenceShort: 'Rapidez',
    readingMinutes: null,
    recommended: false,
  ),
  executive(
    name: 'Executiva',
    pages: '5 páginas',
    description: 'O equilíbrio perfeito entre objetividade e impacto.',
    essenceShort: 'Equilíbrio',
    readingMinutes: 3,
    recommended: true,
  ),
  institutional(
    name: 'Institucional',
    pages: 'até 3 páginas',
    description: 'Linguagem formal para órgãos públicos e licitações.',
    essenceShort: 'Formalidade',
    readingMinutes: null,
    recommended: false,
  ),
  signature(
    name: 'Signature',
    pages: '8–12 páginas',
    description: 'A experiência completa para grandes eventos.',
    essenceShort: 'Experiência máxima',
    readingMinutes: null,
    recommended: false,
  );

  const ProposalTemplate({
    required this.name,
    required this.pages,
    required this.description,
    required this.essenceShort,
    required this.readingMinutes,
    required this.recommended,
  });

  /// Display name of the model (e.g. "Executiva").
  final String name;

  /// Human readable length of the generated document.
  final String pages;

  /// Short value proposition shown on the card.
  final String description;

  /// One-word essence used by the summary label.
  final String essenceShort;

  /// Approximate reading time in minutes, when applicable.
  final int? readingMinutes;

  /// Whether this model is highlighted as the recommended choice.
  final bool recommended;

  /// Reading hint used on the summary line, e.g. "leitura aproximada de 3
  /// minutos". Returns null when there is no defined reading time.
  String? get readingLabel {
    final minutes = readingMinutes;
    if (minutes == null) return null;
    return 'leitura aproximada de $minutes ${minutes == 1 ? 'minuto' : 'minutos'}';
  }
}
