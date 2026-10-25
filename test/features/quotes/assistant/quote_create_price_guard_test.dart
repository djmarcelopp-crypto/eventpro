/// OMO-1 (correção) — o orçamento gerado não pode nascer com R$ 0,00.
///
/// Evidência real: `ORC-2026-0013` e `ORC-2026-0014` foram gravados com 8 itens
/// corretos (nome, unidade, quantidade) e **todos os valores zerados** —
/// `unit_price_cents = 0`, `line_total_cents = 0`, `subtotal_cents = 0`,
/// `total_cents = 0`.
///
/// Causa raiz: `create_quote` tratava `unitPriceCents` **ausente** exatamente
/// como `unitPriceCents = 0` (`_intOr(map['unitPriceCents'], 0)`). O modelo,
/// sem os preços na leitura, omitia o campo — e o port gravava, verificava e
/// reportava sucesso para um orçamento de R$ 0,00, sem nunca reclamar.
///
/// A correção separa as duas situações: **ausente** é lacuna (bloqueia e
/// pergunta); **zero explícito** continua permitido (item de cortesia).
library;

import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_quote_repository.dart';
import '../quotes_test_helpers.dart';

/// Fake issuer port: nenhum asset de logo é necessário.
class _FakeIssuerPort implements AssistantQuoteCompanySnapshotPort {
  @override
  Future<QuoteNewDraftCompanySnapshotResult> capture({
    required String quoteId,
    required DateTime timestamp,
  }) async {
    return QuoteNewDraftCompanySnapshotResult(
      snapshot: QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'MARCELO PP FESTAS & EVENTOS',
          cnpjDigits: '06094656000105',
        ),
        contact: const QuoteCompanyContact(),
        address: const QuoteCompanyAddress(),
        captureStatus: QuoteCompanyCaptureStatus.configured,
        capturedAt: timestamp,
      ),
      copiedLogoReference: 'logo-$quoteId.png',
    );
  }

  @override
  Future<void> rollback(QuoteNewDraftCompanySnapshotResult? captured) async {}
}

void main() {
  var now = DateTime(2026, 10, 16, 9, 0);
  DateTime clock() => now;

  late FakeQuoteRepository repository;
  late QuoteCreateWritePort port;

  setUp(() {
    now = DateTime(2026, 10, 16, 9, 0);
    repository = FakeQuoteRepository();
    final service = QuoteDraftCreationService(repository, clock: clock);
    port = QuoteCreateWritePort(
      createDraft: service.createDraft,
      readById: repository.findById,
      listAll: repository.listAll,
      companySnapshotPort: _FakeIssuerPort(),
      clock: clock,
    );
  });

  /// O payload que produziu o ORC-2026-0014: os oito itens do orçamento 006,
  /// com nome, unidade e quantidade corretos — e **sem** preço unitário, que é
  /// exatamente o que o modelo enviou quando não conseguiu ler os valores.
  Map<String, Object?> itemsWithoutPrice() => {
    'clientDisplayName': 'Cliente Provisório',
    'clientType': 'individual',
    'items': [
      {'name': 'DJ', 'unit': 'Unidade', 'quantity': 1},
      {'name': 'KIT ILUMINAÇÃO CÊNICA', 'unit': 'Pacote', 'quantity': 1},
      {'name': 'KIT PAINEL DE LED P3.9 2X3', 'unit': 'Unidade', 'quantity': 1},
      {'name': 'PRATICÁVEL', 'unit': 'Unidade', 'quantity': 4},
      {'name': 'PAR LED 18X15', 'unit': 'Unidade', 'quantity': 10},
      {'name': 'RIDER BANDA SIMPLIFICADO', 'unit': 'Pacote', 'quantity': 1},
      {'name': 'STROOBO 1000w', 'unit': 'Unidade', 'quantity': 6},
      {'name': 'MOVING HEAD 9R', 'unit': 'Unidade', 'quantity': 6},
    ],
  };

  group('OMO-1 — preço unitário ausente não pode virar R\$ 0,00', () {
    test('prepare BLOQUEIA quando os itens não trazem preço', () async {
      final preparation = await port.prepare(itemsWithoutPrice());

      expect(
        preparation.canProceed,
        isFalse,
        reason: 'um orçamento de R\$ 0,00 não pode chegar à confirmação',
      );
      expect(preparation.question, isNotNull);
      expect(preparation.question, contains('preço'));
      expect(preparation.missingSlots, contains('unitPriceCents'));
      // Nenhum preview de escrita é oferecido para um payload sem valores.
      expect(preparation.preview, isNull);
    });

    test('execute se recusa a gravar itens sem preço', () async {
      final outcome = await port.execute(itemsWithoutPrice());

      expect(outcome.succeeded, isFalse);
      expect(outcome.verified, isFalse);
      expect(await repository.listAll(), isEmpty);
    });

    test('zero EXPLÍCITO continua permitido (item de cortesia)', () async {
      final preparation = await port.prepare({
        'clientDisplayName': 'Cliente Cortesia',
        'items': [
          {'name': 'Cortesia - DJ', 'unit': 'Unidade', 'quantity': 1,
            'unitPriceCents': 0},
          {'name': 'Locação de som', 'unit': 'Unidade', 'quantity': 1,
            'unitPriceCents': 120000},
        ],
      });

      // Zero informado é uma decisão comercial; ausente é dado perdido.
      expect(preparation.canProceed, isTrue);
    });

    test('um item com preço no meio de itens sem preço ainda bloqueia', () async {
      final payload = itemsWithoutPrice();
      final items = (payload['items']! as List)
          .cast<Map<String, Object?>>()
          .toList();
      items[3] = {...items[3], 'unitPriceCents': 20000};
      payload['items'] = items;

      final preparation = await port.prepare(payload);
      expect(preparation.canProceed, isFalse);
      expect(preparation.missingSlots, contains('unitPriceCents'));
    });
  });

  group('OMO-1 — valores persistidos a partir do orçamento de origem', () {
    test('os oito preços viram subtotal, desconto e total corretos', () async {
      // O que a leitura do ORC-2026-0006 entrega (já corrigida pela OMO-1), e
      // que o modelo repassa ao create_quote.
      final source = sampleQuote006();
      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Provisório',
        'clientType': 'individual',
        'items': [
          for (final item in source.items)
            {
              'name': item.name,
              'unit': item.unit,
              'quantity': item.quantity,
              'unitPriceCents': item.unitPriceCents,
            },
        ],
        'discountCents': source.discountCents,
        'freightCents': source.freightCents,
      };

      final preparation = await port.prepare(payload);
      expect(preparation.canProceed, isTrue);
      expect(preparation.summary, contains('8 item(ns)'));
      // O port formata com seu próprio helper (sem separador de milhar).
      expect(preparation.summary.replaceAll('.', ''), contains('R\$ 6000,00'));
      // FASE 4F — a confirmação é a única coisa que o usuário vê antes de
      // gravar: precisa mostrar a conta de cada item, não só o total.
      expect(
        preparation.summary,
        contains('×'),
        reason: 'a proposta confirmada deve mostrar quantidade × preço unitário',
      );
      expect(preparation.summary, contains('Subtotal:'));
      expect(preparation.summary, contains('Total:'));

      final outcome = await port.execute(payload);
      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue);

      final created = (await repository.listAll()).single;
      expect(created.items, hasLength(8));

      // Nenhum preço foi inventado nem distribuído: cada item mantém o valor
      // real do orçamento de origem.
      expect(
        created.items.map((item) => item.unitPriceCents).toList(),
        source.items.map((item) => item.unitPriceCents).toList(),
      );
      expect(
        created.items.map((item) => item.quantity).toList(),
        source.items.map((item) => item.quantity).toList(),
      );

      // Subtotal e total recalculados pelo serviço oficial de criação.
      expect(created.subtotalCents, 880000);
      expect(created.discountCents, 280000);
      expect(created.freightCents, 0);
      expect(created.totalCents, 600000);

      // A leitura de volta confirma o que foi persistido.
      final reread = await repository.findById(created.id);
      expect(reread, isNotNull);
      expect(reread!.items, hasLength(8));
      expect(
        reread.items.fold<int>(0, (sum, item) => sum + item.lineTotalCents),
        880000,
      );
      expect(reread.totalCents, 600000);
    });

    test('a divergência de preço registrada em notes aparece na confirmação',
        () async {
      // FASE 4F — quando o total informado pelo usuário diverge do calculado,
      // o agente registra a divergência em `notes`. O resumo do Write Guard é
      // o que o usuário lê antes de confirmar, então ela precisa estar nele.
      final preparation = await port.prepare(<String, Object?>{
        'clientDisplayName': 'Cliente Provisório',
        'items': [
          {
            'name': 'PRATICÁVEL',
            'unit': 'Unidade',
            'quantity': 9,
            'unitPriceCents': 20000,
          },
        ],
        'notes': 'Total informado R\$ 2.000,00; calculado pelo catálogo '
            '9 × R\$ 200,00 = R\$ 1.800,00.',
      });

      expect(preparation.canProceed, isTrue);
      expect(preparation.summary, contains('9 × R\$ 200,00 = R\$ 1800,00'));
      expect(preparation.summary, contains('Total informado R\$ 2.000,00'));
      expect(preparation.summary, contains('Total: R\$ 1800,00'));
    });

    test('desconto explícito é preservado, nunca redistribuído', () async {
      final source = sampleQuote006();
      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Provisório',
        'items': [
          for (final item in source.items)
            {
              'name': item.name,
              'unit': item.unit,
              'quantity': item.quantity,
              'unitPriceCents': item.unitPriceCents,
            },
        ],
        'discountCents': source.discountCents,
      };

      await port.execute(payload);
      final created = (await repository.listAll()).single;

      // O desconto fica no campo próprio — e os itens continuam somando o
      // subtotal cheio (8.800,00), sem nenhum rateio do desconto entre linhas.
      expect(created.discountCents, 280000);
      expect(created.subtotalCents, 880000);
      expect(created.totalCents, 600000);
    });

    test('sem desconto, o total é a soma dos itens', () async {
      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Provisório',
        'items': [
          {'name': 'DJ', 'unit': 'Unidade', 'quantity': 1,
            'unitPriceCents': 40000},
          {'name': 'PRATICÁVEL', 'unit': 'Unidade', 'quantity': 4,
            'unitPriceCents': 20000},
        ],
      };

      await port.execute(payload);
      final created = (await repository.listAll()).single;

      expect(created.subtotalCents, 120000);
      expect(created.discountCents, 0);
      expect(created.totalCents, 120000);
      expect(created.items.map((item) => item.lineTotalCents), [40000, 80000]);
    });
  });
}
