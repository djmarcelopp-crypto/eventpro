/// Estilo visual aplicado à cena do evento.
///
/// A [VisualStyle] dirige toda a estética do "render conceitual premium":
/// paleta, luz e enquadramento. É uma escolha comercial do usuário, nunca um
/// valor derivado de dados de produção.
enum VisualStyle {
  premium,
  corporate,
  wedding,
  show,
  festival,
  elegant,
  modern,
  sophisticated;

  /// Rótulo comercial em PT-BR exibido na UI de seleção.
  String get label => switch (this) {
    VisualStyle.premium => 'Premium',
    VisualStyle.corporate => 'Corporativo',
    VisualStyle.wedding => 'Casamento',
    VisualStyle.show => 'Show',
    VisualStyle.festival => 'Festival',
    VisualStyle.elegant => 'Elegante',
    VisualStyle.modern => 'Moderno',
    VisualStyle.sophisticated => 'Sofisticado',
  };

  /// Estilo padrão da experiência premium.
  static const VisualStyle defaultStyle = VisualStyle.premium;
}
