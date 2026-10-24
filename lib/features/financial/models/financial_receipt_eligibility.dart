/// Por que um recibo pode (ou não) ser emitido para um lançamento.
///
/// Calculada ANTES de abrir o formulário, para que a UI explique o bloqueio em
/// vez de deixar o usuário preencher dados e falhar no final.
class FinancialReceiptEligibility {
  const FinancialReceiptEligibility({
    required this.canIssue,
    required this.alreadyReceivedCents,
    required this.remainingCents,
    this.blockedReason,
  });

  final bool canIssue;

  /// Soma dos valores já recebidos em recibos ativos deste lançamento.
  final int alreadyReceivedCents;

  /// Saldo ainda não recebido (`valor do lançamento - já recebido`).
  final int remainingCents;

  final String? blockedReason;

  static FinancialReceiptEligibility blocked(
    String reason, {
    int alreadyReceivedCents = 0,
    int remainingCents = 0,
  }) {
    return FinancialReceiptEligibility(
      canIssue: false,
      alreadyReceivedCents: alreadyReceivedCents,
      remainingCents: remainingCents < 0 ? 0 : remainingCents,
      blockedReason: reason,
    );
  }

  static FinancialReceiptEligibility allowed({
    required int alreadyReceivedCents,
    required int remainingCents,
  }) {
    return FinancialReceiptEligibility(
      canIssue: true,
      alreadyReceivedCents: alreadyReceivedCents,
      remainingCents: remainingCents,
    );
  }
}
