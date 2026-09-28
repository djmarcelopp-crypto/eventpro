import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_generator_service.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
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
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_company_logo_storage_service.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../../settings/fakes/fake_company_profile_repository.dart';
import '../fakes/fake_contract_clause_repository.dart';
import '../fakes/fake_contract_event_snapshot_repository.dart';
import 'pdf_text_extractor.dart';

/// Evidência visual (Fase 4): gera o PDF real de CONTRATO e valida que o
/// documento não carrega nenhuma marca de desenvolvimento.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = 'build/evidence_pdfs';

  Future<ContractPdfFonts> loadFonts() {
    return ContractPdfFontLoader.loadFromProjectFiles(
      serifPath: 'assets/fonts/PlayfairDisplay.ttf',
      regularPath: 'assets/fonts/Inter-Regular.ttf',
      semiBoldPath: 'assets/fonts/Inter-SemiBold.ttf',
    );
  }

  Quote buildRealQuote() {
    final now = DateTime(2026, 7, 13, 10);
    return Quote(
      id: 'quote-1',
      number: 'ORC-2026-0016',
      status: QuoteStatus.approved,
      responsibleName: 'Marcelo PP',
      paymentTerms:
          '50% de sinal na reserva e saldo em até 30 dias após o evento.',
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

  Contract buildRealContract() {
    return Contract(
      id: 'ctr-1',
      quoteId: 'quote-1',
      contractNumber: 'CTR-2026-0001',
      status: ContractStatus.generated,
      generatedAt: DateTime(2026, 7, 14),
      createdAt: DateTime(2026, 7, 14),
      updatedAt: DateTime(2026, 7, 14),
    );
  }

  List<ContractClause> buildClauses() {
    return [
      ContractClause(
        id: 'cl-1',
        contractId: 'ctr-1',
        position: 1,
        title: 'DO OBJETO',
        content:
            'A CONTRATANTE {{cliente}} contrata a {{contratada}} para o '
            'evento {{evento}} em {{data_evento}} no local {{local_evento}} '
            'pelo valor de {{valor_total}}, referente ao contrato '
            '{{numero_contrato}} e ao orçamento {{numero_orcamento}}, com '
            '{{forma_pagamento}}.',
        createdAt: DateTime(2026, 7, 14),
        updatedAt: DateTime(2026, 7, 14),
      ),
      ContractClause(
        id: 'cl-2',
        contractId: 'ctr-1',
        position: 2,
        title: 'DO PRAZO',
        content:
            'A execução dos serviços se dará na data do evento, com '
            'montagem no local com antecedência combinada.',
        createdAt: DateTime(2026, 7, 14),
        updatedAt: DateTime(2026, 7, 14),
      ),
    ];
  }

  ContractEventSnapshot buildEventSnapshot() {
    return ContractEventSnapshot(
      contractId: 'ctr-1',
      name: 'Festa Corporativa Anual',
      type: 'Corporativo',
      date: DateTime(2026, 9, 20),
      startTime: '18:00',
      endTime: '23:00',
      venueName: 'Espaço Garden',
      addressSummary: 'Av. Central, 500 • Campo Grande - MS',
      guestCount: 120,
      frozenAt: DateTime(2026, 7, 14),
    );
  }

  test('gera PDF de contrato comercial limpo e valida o texto', () async {
    final generator = ContractPdfGeneratorService(
      quoteRepository: FakeQuoteRepository(initialQuotes: [buildRealQuote()]),
      clauseRepository: FakeContractClauseRepository(
        initialClauses: buildClauses(),
      ),
      companyProfileRepository: FakeCompanyProfileRepository(
        initialProfile: null,
      ),
      logoStorage: FakeQuoteCompanyLogoStorageService(),
      eventSnapshotRepository: FakeContractEventSnapshotRepository(
        initialSnapshots: [buildEventSnapshot()],
      ),
      fontLoader: loadFonts,
    );

    final result = await generator.generate(buildRealContract());

    expect(result.isSuccess, isTrue);
    final bytes = result.bytes!;
    expect(bytes.length, greaterThan(100));

    final output = File('$outDir/contrato.pdf');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(bytes, flush: true);

    final text = extractPdfText(
      bytes,
    ).replaceAll(RegExp(r'\s+'), '').toUpperCase();
    for (final mark in ['RASCUNHO', 'DRAFT', 'DEMO', 'PREVIEW', 'TESTE']) {
      expect(
        text,
        isNot(contains(mark)),
        reason: 'a marca "$mark" não pode aparecer no PDF do contrato',
      );
    }
    expect(text, contains('CTR-2026-0001'));
  });
}
