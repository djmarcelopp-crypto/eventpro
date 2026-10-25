import 'dart:typed_data';

import 'package:eventpro/features/contracts/data/repositories/contract_clause_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_event_snapshot_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/quotes/data/services/quote_company_logo_storage_service.dart';
import 'package:eventpro/features/quotes/data/repositories/quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/settings/data/repositories/company_profile_repository.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:flutter/foundation.dart' show debugPrint;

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
    this.snapshotMissing = false,
  });

  factory ContractPdfGenerationResult.success(Uint8List bytes) {
    return ContractPdfGenerationResult._(bytes: bytes);
  }

  factory ContractPdfGenerationResult.failure(String message) {
    return ContractPdfGenerationResult._(errorMessage: message);
  }

  /// Mensagem amigável padrão quando a geração falha por motivo não
  /// identificável especificamente.
  static const genericFailureMessage =
      'Não foi possível gerar o PDF do contrato.';

  /// O contrato não possui a fotografia congelada do evento
  /// ([ContractEventSnapshot]) — o documento não pode ser reconstruído a
  /// partir do orçamento vivo sem violar o isolamento histórico.
  ///
  /// Preserva [errorMessage] (a falha continua observável para o usuário) e
  /// marca [snapshotMissing] para que a UI explique a causa específica.
  factory ContractPdfGenerationResult.missingSnapshot() =>
      const ContractPdfGenerationResult._(
        errorMessage: genericFailureMessage,
        snapshotMissing: true,
      );

  final Uint8List? bytes;
  final String? errorMessage;

  /// `true` quando a falha é ausência de [ContractEventSnapshot].
  final bool snapshotMissing;

  bool get isSuccess => bytes != null;
}

/// Registra a falha real que impediu a geração do PDF do contrato.
///
/// Injetável para permitir que os testes verifiquem que o erro real é
/// registrado, e não apenas engolido.
typedef ContractPdfErrorLogger =
    void Function(Object error, StackTrace stackTrace);

/// Registro padrão: imprime o erro real e o stack trace no console.
void _logContractPdfError(Object error, StackTrace stackTrace) {
  debugPrint(
    '[ContractPdfGeneratorService] Falha ao gerar o PDF do contrato: '
    '$error\n$stackTrace',
  );
}

/// Erro levantado quando um contrato não possui a fotografia congelada do
/// evento (`ContractEventSnapshot`).
///
/// Não é mascarado: propaga pelo `catch` do [ContractPdfGeneratorService.generate],
/// que registra a causa real via [ContractPdfErrorLogger] e devolve a mensagem
/// amigável ao usuário. Existe separadamente para que o motivo apareça
/// identificado no log, em vez de virar um PDF silenciosamente incompleto.
class ContractEventSnapshotMissingException implements Exception {
  const ContractEventSnapshotMissingException(this.contractId);

  final String contractId;

  @override
  String toString() =>
      'ContractEventSnapshot ausente para o contrato $contractId. '
      'O contrato foi gravado sem a fotografia do evento.';
}

/// Gera o PDF do contrato a partir dos DADOS REAIS do OPPER PRO.
///
/// Independente dos 4 modelos de PDF de orçamento. Dados de origem:
/// - [Contract] + cláusulas persistentes ([ContractClauseRepository]);
/// - [ContractEventSnapshot] congelado na criação do contrato — os DADOS DO
///   EVENTO vêm exclusivamente daqui, nunca do orçamento vivo;
/// - [Quote] vinculado (apenas dados comerciais: itens, valor, condições de
///   pagamento, número e revisão);
/// - [CompanyProfile] das configurações quando o orçamento não possui
///   snapshot de empresa.
class ContractPdfGeneratorService {
  ContractPdfGeneratorService({
    required QuoteRepository quoteRepository,
    required ContractClauseRepository clauseRepository,
    required CompanyProfileRepository companyProfileRepository,
    required QuoteCompanyLogoStorageService logoStorage,
    required ContractEventSnapshotRepository eventSnapshotRepository,
    ContractPdfFontLoaderDelegate? fontLoader,
    ContractPdfErrorLogger? errorLogger,
  }) : _quoteRepository = quoteRepository,
       _clauseRepository = clauseRepository,
       _companyProfileRepository = companyProfileRepository,
       _logoStorage = logoStorage,
       _eventSnapshotRepository = eventSnapshotRepository,
       _fontLoader = fontLoader ?? _assetFontLoader,
       _errorLogger = errorLogger ?? _logContractPdfError;

  final QuoteRepository _quoteRepository;
  final ContractClauseRepository _clauseRepository;
  final CompanyProfileRepository _companyProfileRepository;
  final QuoteCompanyLogoStorageService _logoStorage;
  final ContractEventSnapshotRepository _eventSnapshotRepository;
  final ContractPdfFontLoaderDelegate _fontLoader;
  final ContractPdfErrorLogger _errorLogger;

  static Future<ContractPdfFonts> _assetFontLoader() =>
      ContractPdfFontLoader.loadFromAssets();

  static String verificationCode(Contract contract) =>
      'EVENTPRO|CONTRATO|${contract.contractNumber}|${contract.id}';

  Future<ContractPdfGenerationResult> generate(Contract contract) async {
    try {
      final quote = await _quoteRepository.findById(contract.quoteId);
      final clauses = await _clauseRepository.listByContractId(contract.id);

      // DADOS DO EVENTO: exclusivamente a fotografia congelada do contrato.
      // O orçamento vivo NÃO é consultado para nenhum dado de evento — assim o
      // PDF de um contrato já criado não muda se o orçamento for revisado.
      final eventSnapshot = await _eventSnapshotRepository.findByContractId(
        contract.id,
      );
      if (eventSnapshot == null) {
        throw ContractEventSnapshotMissingException(contract.id);
      }

      final company = quote?.companySnapshot != null
          ? _companyFromSnapshot(quote!)
          : await _companyFromProfile();

      final companyLogo = await ContractPdfLogoLoader.load(
        storage: _logoStorage,
        logoReference:
            quote?.companySnapshot?.logoReference ?? company.logoReference,
      );

      final clientParty = _clientFromQuote(quote);
      final eventData = _eventFromSnapshot(eventSnapshot);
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
    } on ContractEventSnapshotMissingException catch (error, stackTrace) {
      // Causa específica e acionável: o contrato foi gravado sem a fotografia
      // do evento, então o documento histórico não pode ser reconstruído.
      _errorLogger(error, stackTrace);
      return ContractPdfGenerationResult.missingSnapshot();
    } catch (error, stackTrace) {
      // O erro real é registrado para diagnóstico; o usuário recebe apenas a
      // mensagem amigável.
      _errorLogger(error, stackTrace);
      return ContractPdfGenerationResult.failure(
        ContractPdfGenerationResult.genericFailureMessage,
      );
    }
  }

  _CompanySource _companyFromSnapshot(Quote quote) {
    final snapshot = quote.companySnapshot!;
    final addressParts =
        <String?>[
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
        legalRepresentative: snapshot.legalRepresentative?.fullName?.trim(),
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
    final addressParts =
        <String?>[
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
      if (profile.whatsAppDigits != null) 'WhatsApp ${profile.whatsAppDigits}',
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

  /// DADOS DO EVENTO a partir da fotografia congelada do contrato.
  ///
  /// Fonte única: [ContractEventSnapshot]. Nenhum campo é lido do
  /// `QuoteEventSnapshot` vivo — é isso que garante o isolamento histórico do
  /// contrato após uma revisão de dados do evento no orçamento.
  ContractPdfEventData _eventFromSnapshot(ContractEventSnapshot snapshot) {
    return ContractPdfEventData(
      name: snapshot.name,
      type: snapshot.type,
      date: snapshot.date,
      endDate: snapshot.endDate,
      startTime: snapshot.startTime,
      endTime: snapshot.endTime,
      venueName: snapshot.venueName,
      addressSummary: snapshot.addressSummary,
      guestCount: snapshot.guestCount,
      honoreeName: snapshot.honoreeName,
      dayTimesMode: snapshot.dayTimesMode,
      dayTimes: snapshot.dayTimes,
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
  const _CompanySource({required this.party, this.logoReference});

  final ContractPdfParty party;
  final String? logoReference;
}
