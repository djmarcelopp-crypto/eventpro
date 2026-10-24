import 'financial_receipt_payment_method.dart';
import 'financial_receipt_status.dart';

/// Um recibo de pagamento emitido a partir de um lançamento de receita.
///
/// Entidade imutável: representa o documento **como ele foi entregue**. Todos
/// os campos de identificação são um snapshot tirado no ato da emissão — mudar
/// o cadastro da empresa ou do cliente depois não reescreve o passado.
///
/// Regra central: o recibo registra o que foi **efetivamente recebido**, nunca
/// a receita prevista. `receivedAmountCents` é o valor desta emissão;
/// `remainingAmountCents` > 0 significa pagamento parcial — o documento não
/// pode afirmar quitação integral.
class FinancialReceipt {
  const FinancialReceipt({
    required this.id,
    required this.entryId,
    required this.number,
    required this.year,
    required this.sequence,
    required this.status,
    required this.copyCount,
    required this.receivedAmountCents,
    required this.entryAmountCents,
    required this.remainingAmountCents,
    required this.providerName,
    required this.payerName,
    required this.serviceDescription,
    required this.issuedAt,
    required this.issuedDate,
    required this.lastIssuedAt,
    required this.createdAt,
    required this.updatedAt,
    this.paymentMethod,
    this.providerLegalName,
    this.providerDocument,
    this.providerAddress,
    this.providerPhone,
    this.providerEmail,
    this.payerDocument,
    this.quoteNumber,
    this.eventName,
    this.eventDate,
    this.issuedPlace,
    this.cancelledAt,
    this.cancelReason,
  });

  final String id;

  /// Lançamento de receita que originou o recibo.
  final String entryId;

  /// Número único do documento (`REC-2026-0001`).
  final String number;
  final int year;
  final int sequence;
  final FinancialReceiptStatus status;

  /// Quantas vezes o documento já foi emitido (1 = primeira via).
  final int copyCount;

  /// Valor efetivamente recebido nesta emissão.
  final int receivedAmountCents;

  /// Valor total do lançamento no momento da emissão.
  final int entryAmountCents;

  /// Saldo restante depois deste recebimento (`0` = quitação integral).
  final int remainingAmountCents;

  final FinancialReceiptPaymentMethod? paymentMethod;

  final String providerName;
  final String? providerLegalName;
  final String? providerDocument;
  final String? providerAddress;
  final String? providerPhone;
  final String? providerEmail;

  final String payerName;
  final String? payerDocument;

  final String serviceDescription;
  final String? quoteNumber;
  final String? eventName;
  final DateTime? eventDate;
  final String? issuedPlace;

  /// Instante da primeira emissão.
  final DateTime issuedAt;

  /// Data civil da primeira emissão.
  final DateTime issuedDate;

  /// Instante da emissão mais recente.
  final DateTime lastIssuedAt;

  final DateTime? cancelledAt;
  final String? cancelReason;

  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isCancelled => status == FinancialReceiptStatus.cancelled;

  /// Pagamento parcial: o valor recebido é menor que o total de referência.
  bool get isPartial => remainingAmountCents > 0;

  /// Quitação integral do valor de referência.
  bool get isSettled => remainingAmountCents == 0;

  FinancialReceipt copyWith({
    FinancialReceiptStatus? status,
    int? copyCount,
    DateTime? lastIssuedAt,
    DateTime? cancelledAt,
    String? cancelReason,
    DateTime? updatedAt,
    bool clearCancelledAt = false,
    bool clearCancelReason = false,
  }) {
    return FinancialReceipt(
      id: id,
      entryId: entryId,
      number: number,
      year: year,
      sequence: sequence,
      status: status ?? this.status,
      copyCount: copyCount ?? this.copyCount,
      receivedAmountCents: receivedAmountCents,
      entryAmountCents: entryAmountCents,
      remainingAmountCents: remainingAmountCents,
      paymentMethod: paymentMethod,
      providerName: providerName,
      providerLegalName: providerLegalName,
      providerDocument: providerDocument,
      providerAddress: providerAddress,
      providerPhone: providerPhone,
      providerEmail: providerEmail,
      payerName: payerName,
      payerDocument: payerDocument,
      serviceDescription: serviceDescription,
      quoteNumber: quoteNumber,
      eventName: eventName,
      eventDate: eventDate,
      issuedPlace: issuedPlace,
      issuedAt: issuedAt,
      issuedDate: issuedDate,
      lastIssuedAt: lastIssuedAt ?? this.lastIssuedAt,
      cancelledAt: clearCancelledAt ? null : (cancelledAt ?? this.cancelledAt),
      cancelReason: clearCancelReason
          ? null
          : (cancelReason ?? this.cancelReason),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FinancialReceipt &&
            other.id == id &&
            other.entryId == entryId &&
            other.number == number &&
            other.year == year &&
            other.sequence == sequence &&
            other.status == status &&
            other.copyCount == copyCount &&
            other.receivedAmountCents == receivedAmountCents &&
            other.entryAmountCents == entryAmountCents &&
            other.remainingAmountCents == remainingAmountCents &&
            other.paymentMethod == paymentMethod &&
            other.providerName == providerName &&
            other.providerLegalName == providerLegalName &&
            other.providerDocument == providerDocument &&
            other.providerAddress == providerAddress &&
            other.providerPhone == providerPhone &&
            other.providerEmail == providerEmail &&
            other.payerName == payerName &&
            other.payerDocument == payerDocument &&
            other.serviceDescription == serviceDescription &&
            other.quoteNumber == quoteNumber &&
            other.eventName == eventName &&
            other.eventDate == eventDate &&
            other.issuedPlace == issuedPlace &&
            other.issuedAt == issuedAt &&
            other.issuedDate == issuedDate &&
            other.lastIssuedAt == lastIssuedAt &&
            other.cancelledAt == cancelledAt &&
            other.cancelReason == cancelReason &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    entryId,
    number,
    year,
    sequence,
    status,
    copyCount,
    receivedAmountCents,
    entryAmountCents,
    remainingAmountCents,
    paymentMethod,
    providerName,
    providerLegalName,
    providerDocument,
    providerAddress,
    providerPhone,
    providerEmail,
    payerName,
    payerDocument,
    serviceDescription,
    quoteNumber,
    eventName,
    eventDate,
    issuedPlace,
    issuedAt,
    issuedDate,
    lastIssuedAt,
    cancelledAt,
    cancelReason,
    createdAt,
    updatedAt,
  ]);
}
