/// Categorias de elementos visuais que compõem a cena de um evento.
///
/// Cada item do orçamento (ou equipamento planejado) é classificado em um
/// [VisualElementKind] para que o contexto visual saiba o que "desenhar" na
/// cena (palco, som, iluminação, painel de LED, estruturas etc).
enum VisualElementKind {
  stage,
  sound,
  lighting,
  ledPanel,
  structure,
  furniture,
  decoration,
  dj,
  transport,
  other;

  String get label => switch (this) {
    VisualElementKind.stage => 'Palco',
    VisualElementKind.sound => 'Som',
    VisualElementKind.lighting => 'Iluminação',
    VisualElementKind.ledPanel => 'Painel de LED',
    VisualElementKind.structure => 'Estruturas',
    VisualElementKind.furniture => 'Mobiliário',
    VisualElementKind.decoration => 'Decoração',
    VisualElementKind.dj => 'DJ',
    VisualElementKind.transport => 'Transporte',
    VisualElementKind.other => 'Outros',
  };
}

/// Um elemento real de produção mapeado para a cena visual.
///
/// `label` carrega o nome comercial do item (ex.: "Caixa de som 15\"") e
/// `quantity` a quantidade planejada no orçamento/equipamento.
class VisualSceneElement {
  const VisualSceneElement({
    required this.kind,
    required this.label,
    this.quantity = 1,
  });

  final VisualElementKind kind;
  final String label;
  final int quantity;

  @override
  bool operator ==(Object other) {
    return other is VisualSceneElement &&
        other.kind == kind &&
        other.label == label &&
        other.quantity == quantity;
  }

  @override
  int get hashCode => Object.hash(kind, label, quantity);
}
