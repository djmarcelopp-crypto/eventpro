/// CLONAGEM — observações que não envelhecem e reenvio que termina.
///
/// Dois defeitos reais, encontrados na homologação da build 114:
///
/// 1. **Observações desatualizadas.** A cópia nascia com uma observação citando
///    os valores do momento ("desconto de R$ 2.800,00"). Depois de o usuário
///    editar o clone — desconto zerado — o texto continuava afirmando o valor
///    antigo, e é ele que sai no PDF do cliente. A observação de uma cópia agora
///    declara só o fato permanente (de qual orçamento ela veio) e remete os
///    valores ao próprio orçamento.
///
/// 2. **Laço de reenvio.** O modelo reusa `operationId` (`copy-<número>`) e
///    reescreve a observação a cada tentativa. A conferência estrita comparava
///    um texto que o rascunho existente não tem, recusava e pedia reenvio — para
///    sempre. Reenviar a mesma operação agora **termina**: devolve o rascunho
///    que ela já produziu, marcado `created: false`, e, se houver divergência,
///    diz exatamente qual campo divergiu sem alterar nada.
library;

import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_clone_note.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_quote_repository.dart';

void main() {
  final now = DateTime(2026, 10, 20, 11);
  late FakeQuoteRepository quotes;
  late QuoteCreateWritePort port;

  Map<String, Object?> proposal({
    String client = 'Teste Clonagem',
    String operationId = 'copy-ORC-2026-0006',
    String? notes,
    int discountCents = 10000,
  }) => {
    'clientDisplayName': client,
    'operationId': operationId,
    'discountCents': discountCents,
    'notes': ?notes,
    'items': [
      {
        'name': 'DJ',
        'unit': 'Unidade',
        'quantity': 1,
        'unitPriceCents': 40000,
        'catalogItemId': 'cat-dj',
      },
      {
        'name': 'PAR LED 18X15',
        'unit': 'Unidade',
        'quantity': 10,
        'unitPriceCents': 5000,
        'catalogItemId': 'cat-par',
      },
    ],
  };

  setUp(() {
    quotes = FakeQuoteRepository();
    port = QuoteCreateWritePort(
      createDraft: QuoteDraftCreationService(quotes, clock: () => now).createDraft,
      readById: quotes.findById,
      listAll: quotes.listAll,
      clock: () => now,
    );
  });

  group('observações de cópia', () {
    test('texto com desconto é substituído por procedência sem valor', () async {
      final outcome = await port.execute(
        proposal(
          notes: 'Cópia do orçamento ORC-2026-0006. Mesmos itens e desconto de '
              'R\$ 2.800,00.',
        ),
      );

      expect(outcome.verified, isTrue);
      final saved = (await quotes.listAll()).single;
      expect(saved.notes, contains('ORC-2026-0006'));
      expect(saved.notes, isNot(contains('R\$')));
      expect(saved.notes!.toLowerCase(), isNot(contains('2.800')));
      expect(
        saved.notes,
        startsWith(QuoteCloneNote.provenancePrefix),
        reason: 'a procedência é o primeiro fato da observação',
      );
    });

    test('a observação normalizada não muda quando o desconto muda', () async {
      await port.execute(
        proposal(
          notes: 'Cópia do ORC-2026-0006. Desconto de R\$ 2.800,00 mantido.',
        ),
      );
      final saved = (await quotes.listAll()).single;

      // Simula a edição na tela: desconto zerado, observação intocada.
      await quotes.update(
        saved.copyWith(discountCents: 0, totalCents: 90000),
      );
      final edited = (await quotes.listAll()).single;

      expect(edited.notes, saved.notes);
      expect(edited.notes, isNot(contains('R\$')));
      expect(edited.notes!.toLowerCase(), isNot(contains('desconto de')));
      expect(edited.totalCents, 90000);
    });

    test('observação de orçamento comum não é reescrita', () async {
      final outcome = await port.execute(
        proposal(
          operationId: 'orcamento-avulso-1',
          notes: 'Cliente pediu desconto de R\$ 500,00 na entrada.',
        ),
      );

      expect(outcome.verified, isTrue);
      final saved = (await quotes.listAll()).single;
      expect(
        saved.notes,
        'Cliente pediu desconto de R\$ 500,00 na entrada.',
      );
    });

    test('a preparação mostra a mesma observação que será gravada', () async {
      final preparation = await port.prepare(
        proposal(
          notes: 'Cópia do orçamento ORC-2026-0006 — desconto de R\$ 2.800,00.',
        ),
      );
      expect(preparation.canProceed, isTrue);
      expect(
        preparation.summary,
        contains(QuoteCloneNote.provenance('ORC-2026-0006')),
      );

      await port.execute(
        proposal(
          notes: 'Cópia do orçamento ORC-2026-0006 — desconto de R\$ 2.800,00.',
        ),
      );
      final saved = (await quotes.listAll()).single;

      expect(preparation.summary, contains(saved.notes!));
    });

    test('normalização é idempotente', () {
      const first = 'Cópia do orçamento ORC-2026-0006. Desconto de R\$ 2.800,00.';
      final once = QuoteCloneNote.normalize(first)!;
      final twice = QuoteCloneNote.normalize(once)!;
      expect(twice, once);
    });
  });

  group('reenvio da clonagem', () {
    test('mesma operação com observação reescrita termina sem duplicar', () async {
      final first = await port.execute(
        proposal(notes: 'Cópia do ORC-2026-0006 com desconto de R\$ 2.800,00.'),
      );
      expect(first.verified, isTrue);
      final number = first.data!['quoteNumber'] as String;

      // O modelo repete a operação e reescreve a observação, como fazia no
      // laço: antes isto voltava "reenvio" para sempre.
      final second = await port.execute(
        proposal(
          notes: 'Cópia FIEL do orçamento ORC-2026-0006 (8 itens, subtotal '
              'R\$ 8.800,00, desconto R\$ 2.800,00).',
        ),
      );

      expect(second.verified, isTrue, reason: 'reenvio não pode ser recusado');
      expect(second.data!['alreadyExisted'], isTrue);
      expect(second.data!['created'], isFalse);
      expect(second.data!['quoteNumber'], number);
      expect(second.failureReason, isNull);
      expect(await quotes.listAll(), hasLength(1));
    });

    test('divergência de valor devolve o rascunho existente e não grava nada',
        () async {
      final first = await port.execute(
        proposal(notes: 'Cópia do ORC-2026-0006.'),
      );
      final number = first.data!['quoteNumber'] as String;

      final second = await port.execute(
        proposal(discountCents: 0, notes: 'Cópia do ORC-2026-0006.'),
      );

      expect(second.verified, isTrue);
      expect(second.data!['quoteNumber'], number);
      expect(second.data!['created'], isFalse);
      expect(second.data!['divergedFields'], contains('desconto'));
      expect(second.data!['notice'], contains(number));

      final saved = (await quotes.listAll()).single;
      expect(saved.discountCents, 10000, reason: 'o rascunho não é alterado');
      expect(saved.totalCents, 80000);
    });

    test('rascunho já existente e aprovado não é reapresentado como novo',
        () async {
      await port.execute(proposal(notes: 'Cópia do ORC-2026-0006.'));
      final saved = (await quotes.listAll()).single;
      await quotes.update(
        saved.copyWith(status: QuoteStatus.approved),
      );

      final again = await port.execute(proposal(notes: 'Cópia do ORC-2026-0006.'));

      expect(again.succeeded, isFalse);
      expect(again.verified, isFalse);
      expect(again.failureReason, contains('aprovado'));
      expect(await quotes.listAll(), hasLength(1));
    });
  });

  group('QuoteCloneNote', () {
    test('extrai o número de origem da observação e da operação', () {
      expect(
        QuoteCloneNote.sourceNumber('Cópia do orçamento orc-2026-0006.'),
        'ORC-2026-0006',
      );
      expect(
        QuoteCloneNote.sourceNumberFromOperation('copy-ORC-2026-0016'),
        'ORC-2026-0016',
      );
      expect(QuoteCloneNote.sourceNumberFromOperation('orcamento-1'), isNull);
    });

    test('sem origem identificável, nada é inventado', () {
      expect(QuoteCloneNote.normalize(null), isNull);
      expect(
        QuoteCloneNote.normalize('Observação comum.'),
        'Observação comum.',
      );
    });
  });
}
