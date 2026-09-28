import 'dart:convert';
import 'dart:typed_data';

import 'package:eventpro/features/contracts/data/contract_clause_library_seed.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_generator_service.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:eventpro/features/contracts/utils/contract_service.dart';
import 'package:eventpro/features/contracts/utils/contract_write_transaction.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/settings/data/repositories/company_profile_repository.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_company_logo_storage_service.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../fakes/fake_contract_clause_library_repository.dart';
import '../fakes/fake_contract_clause_repository.dart';
import '../fakes/fake_contract_event_snapshot_repository.dart';
import '../fakes/fake_contract_repository.dart';
import '../fakes/fake_contract_template_repository.dart';
import 'pdf_text_extractor.dart';

/// Integração MODELO → CONTRATO → PDF (EVP-PLAY-CONTRATOS).
///
/// Prova o fluxo oficial completo: modelo → selecionar modelo → criar contrato
/// a partir do orçamento → cláusulas COPIADAS para o contrato (sem vínculo
/// mutável) → PDF gerado com as cláusulas persistidas no contrato.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 7, 17, 12);

  Future<ContractPdfFonts> loadFonts() {
    return ContractPdfFontLoader.loadFromProjectFiles(
      serifPath: 'assets/fonts/PlayfairDisplay.ttf',
      regularPath: 'assets/fonts/Inter-Regular.ttf',
      semiBoldPath: 'assets/fonts/Inter-SemiBold.ttf',
    );
  }

  Quote buildQuote() {
    return Quote(
      id: 'quote-1',
      number: 'ORC-2026-0016',
      status: QuoteStatus.approved,
      responsibleName: 'Marcelo PP',
      paymentTerms: '50% de sinal na reserva e saldo em até 30 dias.',
      clientSnapshot: const QuoteClientSnapshot(
        sourceClientId: 'client-1',
        type: QuoteClientType.company,
        displayName: 'Marcelo PP Produções',
        document: '11222333000181',
        whatsApp: '67988887777',
        email: 'comercial@marcelopp.com.br',
        addressSummary: 'Rua das Flores, 100 • Campo Grande - MS',
      ),
      eventSnapshot: QuoteEventSnapshot(
        name: 'Festa Corporativa Anual',
        type: 'Corporativo',
        date: DateTime(2026, 9, 20),
        startTime: '18:00',
        endTime: '23:00',
        venueName: 'Espaço Garden',
        addressSummary: 'Av. Central, 500 • Campo Grande - MS',
        guestCount: 120,
      ),
      items: [
        QuoteLineItem(
          catalogItemId: 'item-1',
          name: 'Pacote premium',
          unit: 'Evento',
          quantity: 1,
          unitPriceCents: 890000,
          lineTotalCents: 890000,
        ),
      ],
      subtotalCents: 890000,
      discountCents: 0,
      freightCents: 0,
      totalCents: 890000,
      companySnapshot: QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'DJ Marcelo PP',
          legalName: 'Marcelo PP Festas LTDA',
          cnpjDigits: '11222333000181',
        ),
        contact: const QuoteCompanyContact(
          whatsAppDigits: '67988887777',
          email: 'contato@djmarcelo.com',
        ),
        address: const QuoteCompanyAddress(
          street: 'Rua Example',
          number: '100',
          city: 'Campo Grande',
          state: 'MS',
        ),
        legalRepresentative: const QuoteCompanyLegalRepresentative(
          fullName: 'Marcelo PP',
          role: 'Sócio',
        ),
        captureStatus: QuoteCompanyCaptureStatus.configured,
        capturedAt: now,
      ),
      statusHistory: [
        QuoteStatusHistoryEntry(
          previousStatus: null,
          newStatus: QuoteStatus.approved,
          changedAt: now,
        ),
      ],
      createdAt: now,
      updatedAt: now,
      approvedAt: now,
    );
  }

  List<ContractClauseLibraryItem> buildLibrary() {
    return [
      for (final seed in ContractClauseLibrarySeed.items)
        ContractClauseLibraryItem(
          id: seed.id,
          title: seed.title,
          summary: seed.summary,
          content: seed.content,
          applicability: seed.applicability,
          active: true,
          position: seed.position,
          createdAt: now,
          updatedAt: now,
        ),
    ];
  }

  ContractTemplate buildTemplate() {
    return ContractTemplate(
      id: 'tpl-1',
      name: 'Prestação de Serviços — Geral',
      active: true,
      clauses: [
        for (var i = 0; i < 3; i++)
          ContractTemplateClause(
            templateId: 'tpl-1',
            libraryClauseId: 'seed-clause-0${i + 1}',
            position: i + 1,
            isMandatory: true,
            createdAt: now,
            updatedAt: now,
          ),
      ],
      createdAt: now,
      updatedAt: now,
    );
  }

  String _latin1(Uint8List bytes) => latin1.decode(bytes, allowInvalid: true);

  String _joinedText(Uint8List bytes) => extractPdfText(bytes);

  String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

  test(
    'modelo → contrato: cláusulas copiadas geram o PDF com conteúdo do contrato',
    () async {
      final contractRepository = FakeContractRepository();
      final templateRepository = FakeContractTemplateRepository(
        initialTemplates: [buildTemplate()],
      );
      final clauseRepository = FakeContractClauseRepository();
      final libraryRepository = FakeContractClauseLibraryRepository(
        initialItems: buildLibrary(),
      );
      final quoteRepository = FakeQuoteRepository(
        initialQuotes: [buildQuote()],
      );
      // Instância única compartilhada com o gerador: o snapshot gravado pelo
      // ContractService na criação é exatamente o que o PDF lê.
      final eventSnapshotRepository = FakeContractEventSnapshotRepository();

      final contractService = ContractService(
        contractRepository: contractRepository,
        templateRepository: templateRepository,
        quoteRepository: quoteRepository,
        clauseRepository: clauseRepository,
        libraryRepository: libraryRepository,
        eventSnapshotRepository: eventSnapshotRepository,
        runInTransaction: directContractWrite,
        clock: () => now,
      );

      // 1. Criar contrato a partir do modelo.
      final created = await contractService.create(
        quoteId: 'quote-1',
        templateId: 'tpl-1',
      );
      expect(created.isSuccess, isTrue);
      final contract = created.contract!;
      expect(contract.templateId, 'tpl-1');

      // 2. Cláusulas COPIADAS com origem rastreada e ordem preservada.
      final clauses = await clauseRepository.listByContractId(contract.id);
      expect(clauses, hasLength(3));
      expect(clauses.map((c) => c.sourceLibraryId).toList(), [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
      ]);
      expect(clauses.map((c) => c.position).toList(), [1, 2, 3]);

      // 3. Alterar o modelo NÃO altera as cláusulas já copiadas.
      await templateRepository.update(
        buildTemplate().copyWith(
          clauses: [
            ContractTemplateClause(
              templateId: 'tpl-1',
              libraryClauseId: 'seed-clause-16',
              position: 1,
              isMandatory: true,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          updatedAt: now.add(const Duration(days: 1)),
        ),
      );
      final unchanged = await clauseRepository.listByContractId(contract.id);
      expect(unchanged.map((c) => c.sourceLibraryId).toList(), [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
      ]);

      // 4. Gerar o PDF com as cláusulas persistidas no contrato.
      final generator = ContractPdfGeneratorService(
        quoteRepository: quoteRepository,
        clauseRepository: clauseRepository,
        companyProfileRepository: const _NullCompanyProfileRepository(),
        logoStorage: FakeQuoteCompanyLogoStorageService(),
        eventSnapshotRepository: eventSnapshotRepository,
        fontLoader: loadFonts,
      );
      final pdf = await generator.generate(
        contract.copyWith(status: ContractStatus.generated),
      );

      expect(pdf.isSuccess, isTrue);
      final content = _latin1(pdf.bytes!);
      final text = _joinedText(pdf.bytes!);

      // Número real do contrato e dados reais do orçamento.
      expect(content, contains('CTR-2026-0001'));
      // Conteúdo das cláusulas COPIADAS aparece no documento.
      expect(_compact(text), contains(_compact('OBJETO DO CONTRATO')));
      expect(_compact(text), contains(_compact('SERVIÇOS CONTRATADOS')));
      expect(
        _compact(text),
        contains(_compact('VALOR E CONDIÇÕES DE PAGAMENTO')),
      );
      // A cláusula adicionada DEPOIS ao modelo (FORO) NÃO aparece no PDF.
      expect(_compact(text), isNot(contains(_compact('FORO'))));
    },
  );

  test(
    'editar cláusula no contrato não altera modelo nem biblioteca',
    () async {
      final templateRepository = FakeContractTemplateRepository(
        initialTemplates: [buildTemplate()],
      );
      final clauseRepository = FakeContractClauseRepository();
      final libraryRepository = FakeContractClauseLibraryRepository(
        initialItems: buildLibrary(),
      );
      final quoteRepository = FakeQuoteRepository(
        initialQuotes: [buildQuote()],
      );
      final eventSnapshotRepository = FakeContractEventSnapshotRepository();

      final contractService = ContractService(
        contractRepository: FakeContractRepository(),
        templateRepository: templateRepository,
        quoteRepository: quoteRepository,
        clauseRepository: clauseRepository,
        libraryRepository: libraryRepository,
        eventSnapshotRepository: eventSnapshotRepository,
        runInTransaction: directContractWrite,
        clock: () => now,
      );

      final created = await contractService.create(
        quoteId: 'quote-1',
        templateId: 'tpl-1',
      );
      final clauses = await clauseRepository.listByContractId(
        created.contract!.id,
      );

      // Edita a cópia dentro do contrato.
      await clauseRepository.update(
        clauses.first.copyWith(
          title: 'OBJETO (EDITADO NO CONTRATO)',
          content: 'Texto exclusivo do contrato.',
          editedFromLibrary: true,
          updatedAt: now.add(const Duration(days: 1)),
        ),
      );

      // Modelo permanece com a referência original.
      final template = await templateRepository.findById('tpl-1');
      expect(template!.clauses.first.libraryClauseId, 'seed-clause-01');
      // Biblioteca permanece intocada.
      final libraryItem = await libraryRepository.findById('seed-clause-01');
      expect(libraryItem!.title, 'OBJETO DO CONTRATO');
      expect(
        _compact(libraryItem.content),
        isNot(contains(_compact('Texto exclusivo do contrato'))),
      );
      // PDF reflete o conteúdo editado no contrato.
      final generator = ContractPdfGeneratorService(
        quoteRepository: quoteRepository,
        clauseRepository: clauseRepository,
        companyProfileRepository: const _NullCompanyProfileRepository(),
        logoStorage: FakeQuoteCompanyLogoStorageService(),
        eventSnapshotRepository: eventSnapshotRepository,
        fontLoader: loadFonts,
      );
      final pdf = await generator.generate(
        created.contract!.copyWith(status: ContractStatus.generated),
      );
      expect(pdf.isSuccess, isTrue);
      final text = _joinedText(pdf.bytes!);
      expect(
        _compact(text),
        contains(_compact('OBJETO (EDITADO NO CONTRATO)')),
      );
    },
  );
}

class _NullCompanyProfileRepository implements CompanyProfileRepository {
  const _NullCompanyProfileRepository();

  @override
  Future<CompanyProfile?> get() async => null;

  @override
  Future<void> upsert(CompanyProfile profile) async {}
}
