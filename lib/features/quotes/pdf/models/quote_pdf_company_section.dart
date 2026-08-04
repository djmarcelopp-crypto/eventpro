class QuotePdfCompanySection {
  const QuotePdfCompanySection({
    required this.tradeName,
    this.legalName,
    this.cnpj,
    this.stateRegistration,
    this.contactLines = const [],
    this.address,
    this.logoReference,
    this.whatsAppDigits,
  });

  final String tradeName;
  final String? legalName;
  final String? cnpj;
  final String? stateRegistration;
  final List<String> contactLines;
  final String? address;
  final String? logoReference;

  /// Raw digits of the company WhatsApp used to build the approval link.
  final String? whatsAppDigits;
}
