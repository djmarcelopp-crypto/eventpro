import 'dart:typed_data';

import 'package:eventpro/features/contracts/data/repositories/contract_clause_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/quotes/data/services/quote_company_logo_storage_service.dart';
import 'package:eventpro/features/quotes/data/repositories/quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/settings/data/repositories/company_profile_repository.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';

import '../models/contract_pdf_ready_data.dart';
import '../services/contract_pdf_document_builder.dart';
import '../services/contract_pdf_logo_loader.dart';
import '../theme/contract_pdf_font_loader.dart';
import '../theme/contract_pdf_fonts.dart';

/// Resultado da geração do PDF do contrato.
class ContractPdfGenerationResult {
  const ContractPdfGenerationResult._({
    this.bytes,
    this.errorMessage,
  });

  factory ContractPdfGenerationResult.success(Uint8List bytes) {
    return ContractPdfGenerationResult._(bytes: bytes);
  }

  factory ContractPdfGenerationResult.failure(String message) {
    return ContractPdfGenerationResult._(errorMessage: message);
  }

  final Uint8List? bytes;
  final String? errorMessage;

  bool get isSuccess => bytes != null;
}

/// Gera o PDF do contrato a partir dos DADOS REAIS do EventPRO.
///
/// Independente dos 4 modelos de PDF de orçamento. Dados de origem:
/// - [Contract] + cláusulas persistentes ([ContractClauseRepository]);
/// - [Quote] vinculado (snapshots de cliente/evento/empresa, itens, valor);
/// - [CompanyProfile] das configurações quando o orçamento não possui
///   snapshot de empresa.
class ContractPdfGeneratorService {
  ContractPdfGeneratorService({
    required QuoteRepository quoteRepository,
    required ContractClauseRepository clauseRepository,
    required CompanyProfileRepository companyProfileRepository,
    required QuoteCompanyLogoStorageService logoStorage,
    ContractPdfFontLoaderDelegate? fontLoader,
  })  : _quoteRepository = quoteRepository,
        _clauseRepository = clauseRepository,
        _companyProfileRepository = companyProfileRepository,
        _logoStorage = logoStorage,
        _fontLoader = fontLoader ?? _assetFontLoader;

  final QuoteRepository _quoteRepository;
  final ContractClauseRepository _clauseRepository;
  final CompanyProfileRepository _companyProfileRepository;
  final QuoteCompanyLogoStorageService _logoStorage;
  final ContractPdfFontLoaderDelegate _fontLoader;

  static Future<ContractPdfFonts> _assetFontLoader() =>
      ContractPdfFontLoader.loadFromAssets();

  static String verificationCode(Contract contract) =>
      'EVENTPRO|CONTRATO|${contract.contractNumber}|${contract.id}';

  Future<ContractPdfGenerationResult> generate(Contract contract) async {
    try {
      final quote = await _quoteRepository.findById(contract.quoteId);
      final clauses = await _clauseRepository.listByContractId(contract.id);
      final company = quote?.companySnapshot != null
          ? _companyFromSnapshot(quote!)
          : await _companyFromProfile();

      final companyLogo = await ContractPdfLogoLoader.load(
        storage: _logoStorage,
        logoReference: quote?.companySnapshot?.logoReference ??
            company.logoReference,
      );

      final clientParty = _clientFromQuote(quote);
      final eventData = _eventFromQuote(quote);
      final services = _servicesFromQuote(quote);
      final paymentTerms = quote?.paymentTerms;

      final fonts = await _fontLoader();
      final data = ContractPdfReadyData(
        contractNumber: contract.contractNumber,
        contractStatusLabel: _statusLabel(contract),
        contractNotes: contract.notes,
        contractId: contract.id,
        company: company.party,
        client: clientParty,
        event: eventData,
        originQuoteNumber: quote?.number,
        quoteRevision: quote?.revision ?? 1,
        totalCents: quote?.totalCents ?? 0,
        paymentTerms: paymentTerms,
        services: services,
        clauses: [
          for (final clause in clauses)
            ContractPdfClause(
              position: clause.position,
              title: clause.title,
              content: clause.content,
              isFromLibrary: clause.isFromLibrary,
            ),
        ],
        verificationCode: verificationCode(contract),
        generatedAt: contract.generatedAt ?? contract.createdAt,
        companyLogo: companyLogo,
        quoteResponsibleName: quote?.responsibleName,
      );

      final builder = ContractPdfDocumentBuilder(fonts: fonts, data: data);
      final bytes = await builder.save();
      return ContractPdfGenerationResult.success(bytes);
    } catch (_) {
      return ContractPdfGenerationResult.failure(
        'Não foi possível gerar o PDF do contrato.',
      );
    }
  }

  _CompanySource _companyFromSnapshot(Quote quote) {
    final snapshot = quote.companySnapshot!;
    final addressParts = <String?>[
      snapshot.address.street,
      snapshot.address.number,
      snapshot.address.neighborhood,
      snapshot.address.city,
      snapshot.address.state,
    ]
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(', ');

    final contactParts = <String>[
      if (snapshot.contact.whatsAppDigits != null)
        'WhatsApp ${snapshot.contact.whatsAppDigits}',
      if (snapshot.contact.phoneDigits != null)
        'Tel. ${snapshot.contact.phoneDigits}',
      if (snapshot.contact.email != null) snapshot.contact.email!,
      if (snapshot.contact.website != null) snapshot.contact.website!,
    ];

    return _CompanySource(
      party: ContractPdfParty(
        displayName: snapshot.identification.tradeName,
        legalName: snapshot.identification.legalName,
        document: snapshot.identification.cnpjDigits,
        address: addressParts.isEmpty ? null : addressParts,
        contact: contactParts.isEmpty ? null : contactParts.join(' • '),
        legalRepresentative:
            snapshot.legalRepresentative?.fullName?.trim(),
        legalRepresentativeRole: snapshot.legalRepresentative?.role?.trim(),
      ),
      logoReference: snapshot.logoReference,
    );
  }

  Future<_CompanySource> _companyFromProfile() async {
    final profile = await _companyProfileRepository.get();
    if (profile == null) {
      return _CompanySource(
        party: const ContractPdfParty(displayName: 'Contratada'),
      );
    }
    final addressParts = <String?>[
      profile.address.street,
      profile.address.number,
      profile.address.neighborhood,
      profile.address.city,
      profile.address.state,
    ]
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(', ');

    final contactParts = <String>[
      if (profile.whatsAppDigits != null)
        'WhatsApp ${profile.whatsAppDigits}',
      if (profile.phoneDigits != null) 'Tel. ${profile.phoneDigits}',
      if (profile.email != null) profile.email!,
      if (profile.website != null) profile.website!,
    ];

    return _CompanySource(
      party: ContractPdfParty(
        displayName: profile.tradeName,
        legalName: profile.legalName,
        document: profile.cnpjDigits,
        address: addressParts.isEmpty ? null : addressParts,
        contact: contactParts.isEmpty ? null : contactParts.join(' • '),
        legalRepresentative: profile.legalRepresentative?.fullName?.trim(),
        legalRepresentativeRole: profile.legalRepresentative?.role?.trim(),
      ),
      logoReference: profile.logoReference,
    );
  }

  ContractPdfParty _clientFromQuote(Quote? quote) {
    final client = quote?.clientSnapshot;
    if (client == null) {
      return const ContractPdfParty(displayName: 'Contratante');
    }
    final contactParts = <String>[
      if (client.whatsApp != null) 'WhatsApp ${client.whatsApp}',
      if (client.phone != null) 'Tel. ${client.phone}',
      if (client.email != null) client.email!,
    ];
    return ContractPdfParty(
      displayName: client.displayName,
      legalName: client.legalName,
      document: client.document,
      address: client.addressSummary,
      contact: contactParts.isEmpty ? null : contactParts.join(' • '),
    );
  }

  ContractPdfEventData _eventFromQuote(Quote? quote) {
    final event = quote?.eventSnapshot;
    if (event == null) return const ContractPdfEventData();
    return ContractPdfEventData(
      name: event.name,
      type: event.type,
      date: event.date,
      startTime: event.startTime,
      endTime: event.endTime,
      venueName: event.venueName,
      addressSummary: event.addressSummary,
      guestCount: event.guestCount,
    );
  }

  List<ContractPdfServiceItem> _servicesFromQuote(Quote? quote) {
    final items = quote?.items ?? const [];
    return [
      for (final item in items)
        ContractPdfServiceItem(
          name: item.name,
          quantity: item.quantity,
          unit: item.unit,
          unitPriceCents: item.unitPriceCents,
          totalCents: item.lineTotalCents,
        ),
    ];
  }

  String _statusLabel(Contract contract) {
    return switch (contract.status) {
      ContractStatus.draft => 'Rascunho',
      ContractStatus.generated => 'Gerado',
      ContractStatus.sent => 'Aguardando assinatura',
      ContractStatus.signed => 'Assinado',
      ContractStatus.cancelled => 'Cancelado',
      ContractStatus.expired => 'Expirado',
    };
  }
}

typedef ContractPdfFontLoaderDelegate = Future<ContractPdfFonts> Function();

class _CompanySource {
  const _CompanySource({
    required this.party,
    this.logoReference,
  });

  final ContractPdfParty party;
  final String? logoReference;
}
