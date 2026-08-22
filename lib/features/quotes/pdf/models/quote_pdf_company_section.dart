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
    this.phoneDigits,
    this.email,
    this.website,
    this.instagram,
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

  /// Raw digits of the company phone (non-WhatsApp), when distinct from
  /// [whatsAppDigits]. Used to keep the plain phone number visible in the
  /// PDF footer while the channels stay clickable.
  final String? phoneDigits;

  /// Company contact channels kept structured so the PDF footer can render
  /// functional, clickable links (Instagram, website and e-mail).
  final String? email;
  final String? website;
  final String? instagram;
}
