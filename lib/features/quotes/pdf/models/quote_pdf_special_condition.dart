/// Estrutura comercial preparada (INERTE) para a futura funcionalidade
/// "Ajustar proposta" / "Condição especial".
///
/// Nesta etapa NENHUM recálculo é feito: o valor é apenas transportado no
/// modelo do documento e NÃO é aplicado ao subtotal/total nem persistido.
/// O motor financeiro (QuotePdfFinancialSummary / QuoteCalculator) permanece
/// intocado; quando a negociação for implementada, o percentual deverá ser
/// convertido em centavos e aplicado SOMENTE no ponto autorizado pelo PO.
///
/// Nomenclatura oficial: "Condição especial" (nunca "Cupom de desconto").
enum QuotePdfSpecialConditionPreset {
  /// Nenhuma condição especial aplicada.
  none,

  /// Condição especial fixa de 5% sobre o subtotal.
  fivePercent,

  /// Condição especial fixa de 10% sobre o subtotal.
  tenPercent,

  /// Percentual personalizado definido pelo usuário.
  custom,
}

class QuotePdfSpecialCondition {
  const QuotePdfSpecialCondition({
    this.preset = QuotePdfSpecialConditionPreset.none,
    this.customPercent,
  });

  final QuotePdfSpecialConditionPreset preset;

  /// Percentual personalizado (ex.: 7.5 = 7,5%). Válido apenas quando
  /// [preset] é [QuotePdfSpecialConditionPreset.custom].
  final double? customPercent;

  /// Percentual efetivo da condição, quando definido. Não recalcula nada.
  double? get effectivePercent {
    return switch (preset) {
      QuotePdfSpecialConditionPreset.none => null,
      QuotePdfSpecialConditionPreset.fivePercent => 5,
      QuotePdfSpecialConditionPreset.tenPercent => 10,
      QuotePdfSpecialConditionPreset.custom => customPercent,
    };
  }

  bool get isEmpty => preset == QuotePdfSpecialConditionPreset.none;
}
