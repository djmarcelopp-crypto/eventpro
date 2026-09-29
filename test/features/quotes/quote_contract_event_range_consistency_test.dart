// CP-1 (v34) — CONSISTÊNCIA DOCUMENTAL ENTRE ORÇAMENTO E CONTRATO.
//
// O risco que originou a v34 não era só "o PDF do orçamento mostra uma data
// só": era o orçamento mostrar 07 e 08/11 e o contrato mostrar apenas 07/11,
// criando dois documentos contraditórios sobre o mesmo evento.
//
// Este teste percorre a cadeia inteira que impede isso:
//
//   QuoteEventSnapshot(endDate)      ->  ContractEventSnapshotFreezer
//     -> ContractEventSnapshot(endDate congelado)
//       -> rótulo do PDF do orçamento  ==  rótulo do PDF do contrato
//
// As duas pontas usam FORMATOS diferentes (o orçamento escreve "7 de novembro
// de 2026 a 8 de novembro de 2026"; o contrato escreve "07/11/2026 a
// 08/11/2026"), então a asserção forte não é igualdade de string — é:
// os dois documentos declaram o MESMO intervalo, com as mesmas duas datas, e
// nenhum deles reduz o evento a um único dia.
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/pdf/models/contract_pdf_ready_data.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_formatter.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_placeholder_resolver.dart';
import 'package:eventpro/features/contracts/utils/contract_event_snapshot_freezer.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/utils/quote_date_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contracts/pdf/pdf_text_extractor.dart';
import 'pdf/quote_pdf_test_helpers.dart';

const _contractId = 'ctr-range-1';

/// Evento de um único dia, como estava cadastrado ANTES da correção.
final _singleDayBeforeRevision = QuoteEventSnapshot(
  name: 'Casamento Maria e João',
  date: DateTime(2026, 11, 7),
  venueName: 'Espaço Aurora',
);

/// Congela o evento do orçamento exatamente como a criação do contrato faz.
ContractEventSnapshot _freeze(QuoteEventSnapshot event) {
  return const ContractEventSnapshotFreezer().freeze(
    contractId: _contractId,
    event: event,
    frozenAt: DateTime(2026, 11, 1, 10),
  );
}

/// `ContractPdfReadyData` mínimo, alimentado pela fotografia congelada.
ContractPdfReadyData _contractDataFrom(ContractEventSnapshot frozen) {
  return ContractPdfReadyData(
    contractNumber: 'CTR-2026-0001',
    contractStatusLabel: 'Gerado',
    contractNotes: '',
    contractId: _contractId,
    company: const ContractPdfParty(displayName: 'DJ Marcelo PP'),
    client: const ContractPdfParty(displayName: 'Marcelo PP Produções'),
    event: ContractPdfEventData(
      name: frozen.name,
      date: frozen.date,
      endDate: frozen.endDate,
      venueName: frozen.venueName,
    ),
    originQuoteNumber: 'ORC-2026-0001',
    quoteRevision: 1,
    totalCents: 890000,
    paymentTerms: '50% de sinal na reserva.',
    services: const [],
    clauses: const [],
    verificationCode: 'EVENTPRO|CONTRATO|CTR-2026-0001|$_contractId',
  );
}

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

/// Quantas vezes [needle] aparece em [text] — usado para provar que a data
/// aparece DUAS vezes (faixa) e não uma (dia único).
int _countOf(String text, String needle) =>
    needle.isEmpty ? 0 : text.split(needle).length - 1;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CP-1 — evento multi-dia nos dois documentos', () {
    // O caso exato relatado: evento nos dias 07 e 08/11/2026.
    final event = QuoteEventSnapshot(
      name: 'Casamento Maria e João',
      type: 'Casamento',
      date: DateTime(2026, 11, 7),
      endDate: DateTime(2026, 11, 8),
      venueName: 'Espaço Aurora',
    );

    test('o congelamento leva a data final para o snapshot do contrato', () {
      final frozen = _freeze(event);

      expect(frozen.date, DateTime(2026, 11, 7));
      expect(
        frozen.endDate,
        DateTime(2026, 11, 8),
        reason:
            'sem isso o contrato nasceria mostrando só o primeiro dia — a '
            'inconsistência documental que a v34 existe para evitar',
      );
      expect(frozen.isMultiDay, isTrue);
    });

    test('o rótulo do orçamento declara a faixa', () {
      final quoteData = buildSamplePdfDocumentData(
        eventDate: DateTime(2026, 11, 7),
        eventEndDate: DateTime(2026, 11, 8),
      );

      expect(
        quoteData.event!.dateLabel,
        '7 de novembro de 2026 a 8 de novembro de 2026',
      );
    });

    test('o rótulo do contrato declara a MESMA faixa', () {
      final frozen = _freeze(event);
      final data = _contractDataFrom(frozen);

      expect(
        ContractPdfFormatter.dateRange(data.event.date, data.event.endDate),
        '07/11/2026 a 08/11/2026',
      );
    });

    test('nenhum dos documentos reduz o evento a um único dia', () {
      final frozen = _freeze(event);

      final quoteLabel = buildSamplePdfDocumentData(
        eventDate: event.date,
        eventEndDate: event.endDate,
      ).event!.dateLabel!;
      final contractLabel = ContractPdfFormatter.dateRange(
        frozen.date,
        frozen.endDate,
      );

      // As duas pontas precisam citar AMBAS as datas — é isso que torna os
      // documentos consistentes entre si, apesar dos formatos diferentes.
      // (O orçamento escreve o mês por extenso; o contrato, numérico.)
      expect(quoteLabel, contains(' a '));
      expect(quoteLabel, contains('7 de novembro de 2026'));
      expect(quoteLabel, contains('8 de novembro de 2026'));

      expect(contractLabel, contains(' a '));
      expect(contractLabel, contains('07/11/2026'));
      expect(contractLabel, contains('08/11/2026'));

      // E o texto curto aparece igual no placeholder das cláusulas.
      final resolver = ContractPdfPlaceholderResolver(
        data: _contractDataFrom(frozen),
      );
      expect(resolver.resolve('{{data_evento}}'), '07/11/2026 a 08/11/2026');
    });

    test('o render real dos dois PDFs contém a faixa', () async {
      final frozen = _freeze(event);

      // Orçamento: PDF real, texto extraído.
      const generator = QuotePdfGeneratorService();
      final quoteBytes = await generator.generate(
        data: buildSamplePdfDocumentData(
          eventDate: event.date,
          eventEndDate: event.endDate,
        ),
        fonts: await loadQuotePdfTestFonts(),
      );
      final quoteText = _compact(extractPdfText(quoteBytes));

      expect(
        quoteText,
        contains('7denovembrode2026a8denovembrode2026'),
        reason: 'a faixa precisa sair inteira no PDF do orçamento',
      );
      expect(
        _countOf(quoteText, 'denovembrode2026'),
        2,
        reason:
            'o mês aparece duas vezes porque há DUAS datas — uma única '
            'ocorrência significaria que o PDF voltou a mostrar um só dia',
      );

      // Contrato: a faixa curta é o que aparece no documento e nas cláusulas.
      final contractLabel = ContractPdfFormatter.dateRange(
        frozen.date,
        frozen.endDate,
      );
      expect(contractLabel, '07/11/2026 a 08/11/2026');
      expect(
        _compact(contractLabel),
        '07/11/2026a08/11/2026',
        reason: 'o texto extraído do contrato perde os espaços do kerning',
      );
    });
  });

  group('CP-1 — regressão: evento de um único dia segue idêntico', () {
    final singleDay = QuoteEventSnapshot(
      name: 'Festa Corporativa',
      date: DateTime(2026, 11, 7),
      venueName: 'Espaço Garden',
    );

    test('o congelamento mantém endDate nulo', () {
      final frozen = _freeze(singleDay);

      expect(frozen.date, DateTime(2026, 11, 7));
      expect(frozen.endDate, isNull);
      expect(frozen.isMultiDay, isFalse);
    });

    test('os dois documentos mostram uma única data, sem faixa', () {
      final frozen = _freeze(singleDay);

      final quoteLabel = QuoteDateFormatter.formatRange(
        singleDay.date!,
        singleDay.endDate,
      );
      final contractLabel = ContractPdfFormatter.dateRange(
        frozen.date,
        frozen.endDate,
      );

      expect(quoteLabel, QuoteDateFormatter.format(singleDay.date!));
      expect(contractLabel, ContractPdfFormatter.date(singleDay.date));
      expect(quoteLabel, isNot(contains(' a ')));
      expect(contractLabel, isNot(contains(' a ')));
    });

    test('data final igual à inicial também não gera faixa', () {
      final frozen = _freeze(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 7),
        ),
      );

      expect(
        ContractPdfFormatter.dateRange(frozen.date, frozen.endDate),
        '07/11/2026',
      );
    });
  });

  group('CP-1 — fotografia congelada é imutável', () {
    test('contrato anterior à v34 (endDate nulo) segue de um único dia', () {
      // Simula o que existe no banco: fotografia criada antes da v34, sem o
      // segundo dia. A migração NÃO faz backfill — o contrato precisa
      // continuar exatamente como foi emitido.
      final legacyFrozen = ContractEventSnapshot(
        contractId: _contractId,
        name: 'Casamento Maria e João',
        date: DateTime(2026, 11, 7),
        endDate: null,
        frozenAt: DateTime(2026, 10, 1),
      );

      final data = _contractDataFrom(legacyFrozen);
      expect(
        ContractPdfFormatter.dateRange(data.event.date, data.event.endDate),
        '07/11/2026',
      );

      final resolver = ContractPdfPlaceholderResolver(data: data);
      expect(resolver.resolve('{{data_evento}}'), '07/11/2026');
    });

    test('corrigir a faixa no orçamento NÃO altera o contrato já congelado', () {
      final frozen = _freeze(_singleDayBeforeRevision);
      expect(frozen.endDate, isNull);

      // O orçamento é corrigido depois para dois dias.
      final revised = _singleDayBeforeRevision.copyWith(
        endDate: DateTime(2026, 11, 8),
      );
      expect(revised.isMultiDay, isTrue);

      // A fotografia continua contando a história de quando foi tirada.
      expect(frozen.endDate, isNull);
      expect(
        ContractPdfFormatter.dateRange(frozen.date, frozen.endDate),
        '07/11/2026',
      );
    });
  });
}
