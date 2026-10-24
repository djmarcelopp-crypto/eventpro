import '../../../utils/money_in_words.dart';
import '../../../../quotes/utils/quote_money_display.dart';

/// Textos normativos do recibo.
///
/// Ficam isolados do desenho do PDF para serem verificáveis por teste: são a
/// parte do documento que carrega consequência jurídica — em especial a
/// proibição de afirmar quitação integral quando o pagamento foi parcial.
abstract class FinancialReceiptPdfWording {
  static const partialStatus = 'PAGAMENTO PARCIAL';
  static const settledStatus = 'QUITAÇÃO INTEGRAL';
  static const cancelledStatus = 'CANCELADO';

  static const partialDisclaimer =
      'Este recibo refere-se a pagamento PARCIAL e NÃO representa quitação '
      'integral do valor do lançamento.';

  static const nonFiscalNotice =
      'Documento não fiscal. Este recibo não substitui nota fiscal e não é '
      'documento de arrecadação.';

  /// Rótulo de situação exibido na faixa superior.
  static String statusLabel({
    required bool isCancelled,
    required bool isPartial,
  }) {
    if (isCancelled) {
      return cancelledStatus;
    }
    return isPartial ? partialStatus : settledStatus;
  }

  /// Declaração do recebedor.
  ///
  /// Integral: afirma quitação **do lançamento**, porque o saldo restante é
  /// zero nos dados reais. Parcial: afirma apenas o que foi recebido e mantém
  /// o saldo em aberto explicitamente.
  static String declaration({
    required int receivedAmountCents,
    required int remainingAmountCents,
  }) {
    final amount =
        '${QuoteMoneyDisplay.format(receivedAmountCents)} '
        '(${MoneyInWords.fromCents(receivedAmountCents)})';

    if (remainingAmountCents > 0) {
      return 'Para clareza e validade, o recebedor declara ter recebido do '
          'pagador a importância de $amount, a título de pagamento parcial '
          'referente ao serviço descrito acima, permanecendo em aberto o '
          'saldo de ${QuoteMoneyDisplay.format(remainingAmountCents)}.';
    }

    return 'Para clareza e validade, o recebedor declara ter recebido do '
        'pagador a importância de $amount, correspondente à quitação do '
        'lançamento identificado acima.';
  }
}
