import 'financial_receipt_payment_method.dart';

/// Dados de identificação congelados no recibo no ato da emissão.
///
/// Tudo aqui vem de dados REAIS já cadastrados (empresa, orçamento, cliente)
/// ou é digitado pelo usuário no formulário. Campo ausente permanece nulo e é
/// omitido do PDF — nenhum dado fiscal é inventado, nenhum placeholder do tipo
/// "CPF: ___" é impresso.
class FinancialReceiptSnapshot {
  const FinancialReceiptSnapshot({
    required this.providerName,
    required this.payerName,
    required this.serviceDescription,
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
  });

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

  /// Local de emissão (`Cidade/UF`), quando informado.
  final String? issuedPlace;

  FinancialReceiptSnapshot copyWith({
    String? providerName,
    String? providerLegalName,
    String? providerDocument,
    String? providerAddress,
    String? providerPhone,
    String? providerEmail,
    String? payerName,
    String? payerDocument,
    String? serviceDescription,
    String? quoteNumber,
    String? eventName,
    DateTime? eventDate,
    String? issuedPlace,
    bool clearPayerDocument = false,
    bool clearQuoteNumber = false,
    bool clearEventName = false,
    bool clearEventDate = false,
    bool clearIssuedPlace = false,
  }) {
    return FinancialReceiptSnapshot(
      providerName: providerName ?? this.providerName,
      providerLegalName: providerLegalName ?? this.providerLegalName,
      providerDocument: providerDocument ?? this.providerDocument,
      providerAddress: providerAddress ?? this.providerAddress,
      providerPhone: providerPhone ?? this.providerPhone,
      providerEmail: providerEmail ?? this.providerEmail,
      payerName: payerName ?? this.payerName,
      payerDocument: clearPayerDocument
          ? null
          : (payerDocument ?? this.payerDocument),
      serviceDescription: serviceDescription ?? this.serviceDescription,
      quoteNumber: clearQuoteNumber
          ? null
          : (quoteNumber ?? this.quoteNumber),
      eventName: clearEventName ? null : (eventName ?? this.eventName),
      eventDate: clearEventDate ? null : (eventDate ?? this.eventDate),
      issuedPlace: clearIssuedPlace ? null : (issuedPlace ?? this.issuedPlace),
    );
  }
}

/// Pedido de emissão de recibo: o que o usuário informou no formulário.
class FinancialReceiptDraft {
  const FinancialReceiptDraft({
    required this.entryId,
    required this.receivedAmountCents,
    required this.snapshot,
    this.paymentMethod,
  });

  final String entryId;

  /// Valor efetivamente recebido nesta emissão.
  final int receivedAmountCents;

  final FinancialReceiptPaymentMethod? paymentMethod;

  final FinancialReceiptSnapshot snapshot;
}
