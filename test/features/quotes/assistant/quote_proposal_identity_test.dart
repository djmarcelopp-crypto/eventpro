/// Identidade da proposta comercial — testes puros, sem I/O.
///
/// A regra que estes testes travam: a identidade é da **operação**, portanto
///
/// * não muda com o dia do relógio (retomada e retry não podem duplicar), e
/// * muda quando muda **qualquer** campo comercial (propostas distintas não
///   podem ser fundidas).
library;

import 'package:eventpro/features/quotes/assistant/quote_proposal_identity.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:flutter_test/flutter_test.dart';

Quote proposal({
  String client = 'Maria Vitoria',
  QuoteClientType clientType = QuoteClientType.individual,
  String? eventName = 'Casamento',
  DateTime? eventDate,
  DateTime? eventEndDate,
  String? venueName = 'Salão Aurora',
  int? guestCount = 120,
  String? eventType,
  String? honoreeName,
  String? notes,
  List<QuoteLineItem>? items,
  int discountCents = 0,
  int freightCents = 0,
  String status = 'draft',
}) {
  return Quote(
    id: 'pending',
    number: 'IGNORED',
    status: QuoteStatus.values.firstWhere((value) => value.name == status),
    clientSnapshot: QuoteClientSnapshot(
      type: clientType,
      displayName: client,
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: eventName,
      type: eventType,
      date: eventDate,
      endDate: eventEndDate,
      venueName: venueName,
      guestCount: guestCount,
      honoreeName: honoreeName,
    ),
    items:
        items ??
        [
          QuoteLineItem(
            name: 'DJ',
            unit: 'un',
            quantity: 1,
            unitPriceCents: 80000,
            lineTotalCents: 80000,
          ),
        ],
    subtotalCents: 0,
    discountCents: discountCents,
    freightCents: freightCents,
    totalCents: 0,
    statusHistory: const [],
    notes: notes,
    createdAt: DateTime(2026, 10, 14),
    updatedAt: DateTime(2026, 10, 14),
  );
}

void main() {
  group('derivação do id', () {
    test('os ids têm prefixo identificável e digest de 64 bits', () {
      final derived = QuoteProposalIdentity.draftIdFor(proposal());
      final explicit = QuoteProposalIdentity.draftIdFor(
        proposal(),
        operationId: 'op-1',
      );

      expect(derived, startsWith(QuoteProposalIdentity.derivedPrefix));
      expect(explicit, startsWith(QuoteProposalIdentity.explicitPrefix));
      expect(derived, startsWith(QuoteProposalIdentity.assistantPrefix));
      expect(
        derived.substring(QuoteProposalIdentity.derivedPrefix.length).length,
        16,
        reason: 'duas trilhas de 32 bits — 32 bits sozinhos colidem cedo '
            'demais para servir de identidade',
      );
    });

    test('é determinístico entre execuções', () {
      expect(
        QuoteProposalIdentity.draftIdFor(proposal()),
        QuoteProposalIdentity.draftIdFor(proposal()),
      );
    });

    test('a identidade da proposta NÃO depende do relógio', () {
      // O defeito anterior: o dia do relógio entrava no canonical, então a
      // mesma proposta retomada no dia seguinte virava outro orçamento.
      final today = proposal();
      final sameProposalOtherDay = proposal();

      expect(
        QuoteProposalIdentity.canonical(today),
        QuoteProposalIdentity.canonical(sameProposalOtherDay),
      );
      expect(
        QuoteProposalIdentity.draftIdFor(today),
        QuoteProposalIdentity.draftIdFor(sameProposalOtherDay),
      );
    });

    test('campos de estado do registro não entram na identidade', () {
      // id, number, status e datas de criação são estado, não proposta.
      final base = proposal();
      final otherState = proposal(status: 'approved');

      expect(
        QuoteProposalIdentity.draftIdFor(base),
        QuoteProposalIdentity.draftIdFor(otherState),
      );
    });

    test('a ordem dos itens não muda a proposta', () {
      final a = proposal(
        items: [
          QuoteLineItem(
            name: 'DJ',
            unit: 'un',
            quantity: 1,
            unitPriceCents: 80000,
            lineTotalCents: 80000,
          ),
          QuoteLineItem(
            name: 'Iluminação',
            unit: 'un',
            quantity: 1,
            unitPriceCents: 190000,
            lineTotalCents: 190000,
          ),
        ],
      );
      final b = proposal(
        items: [
          QuoteLineItem(
            name: 'Iluminação',
            unit: 'un',
            quantity: 1,
            unitPriceCents: 190000,
            lineTotalCents: 190000,
          ),
          QuoteLineItem(
            name: 'DJ',
            unit: 'un',
            quantity: 1,
            unitPriceCents: 80000,
            lineTotalCents: 80000,
          ),
        ],
      );

      expect(QuoteProposalIdentity.sameProposal(a, b), isTrue);
    });
  });

  group('propostas distintas nunca são a mesma', () {
    test('outra data do evento', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(eventDate: DateTime(2026, 11, 20)),
          proposal(eventDate: DateTime(2026, 11, 21)),
        ),
        isFalse,
      );
    });

    test('data do evento ausente difere de data informada', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(eventDate: null),
          proposal(eventDate: DateTime(2026, 11, 20)),
        ),
        isFalse,
      );
    });

    test('data final distinta (evento multi-dia)', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(eventDate: DateTime(2026, 11, 20)),
          proposal(
            eventDate: DateTime(2026, 11, 20),
            eventEndDate: DateTime(2026, 11, 22),
          ),
        ),
        isFalse,
      );
    });

    test('quantidade de convidados', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(guestCount: 120),
          proposal(guestCount: 150),
        ),
        isFalse,
      );
    });

    test('unidade do item', () {
      QuoteLineItem item(String unit) => QuoteLineItem(
        name: 'DJ',
        unit: unit,
        quantity: 1,
        unitPriceCents: 80000,
        lineTotalCents: 80000,
      );

      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(items: [item('un')]),
          proposal(items: [item('diária')]),
        ),
        isFalse,
      );
    });

    test('tipo de cliente', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(clientType: QuoteClientType.individual),
          proposal(clientType: QuoteClientType.company),
        ),
        isFalse,
      );
    });

    test('tipo do evento, homenageado e observações', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(eventType: 'Casamento'),
          proposal(eventType: 'Aniversário'),
        ),
        isFalse,
      );
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(honoreeName: 'Sofia'),
          proposal(honoreeName: 'Rafael'),
        ),
        isFalse,
      );
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(notes: 'Entrada às 20h'),
          proposal(notes: 'Entrada às 22h'),
        ),
        isFalse,
      );
    });

    test('valor unitário, quantidade, desconto e frete', () {
      QuoteLineItem item({double quantity = 1, int unitPriceCents = 80000}) =>
          QuoteLineItem(
            name: 'DJ',
            unit: 'un',
            quantity: quantity,
            unitPriceCents: unitPriceCents,
            lineTotalCents: 80000,
          );

      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(items: [item(unitPriceCents: 80000)]),
          proposal(items: [item(unitPriceCents: 90000)]),
        ),
        isFalse,
      );
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(items: [item(quantity: 1)]),
          proposal(items: [item(quantity: 2)]),
        ),
        isFalse,
      );
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(),
          proposal(discountCents: 5000),
        ),
        isFalse,
      );
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(),
          proposal(freightCents: 10000),
        ),
        isFalse,
      );
    });

    test('item acrescentado ou removido', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(),
          proposal(
            items: [
              QuoteLineItem(
                name: 'DJ',
                unit: 'un',
                quantity: 1,
                unitPriceCents: 80000,
                lineTotalCents: 80000,
              ),
              QuoteLineItem(
                name: 'Iluminação',
                unit: 'un',
                quantity: 1,
                unitPriceCents: 190000,
                lineTotalCents: 190000,
              ),
            ],
          ),
        ),
        isFalse,
      );
    });

    test('outro cliente', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(client: 'Maria Vitoria'),
          proposal(client: 'João Batista'),
        ),
        isFalse,
      );
    });
  });

  group('quantidade estável', () {
    test('inteiro não vira decimal', () {
      // A quantidade é double: sem normalizar, `2` conferido em memória e `2.0`
      // lido do banco produziriam canonical diferente para a MESMA proposta.
      expect(QuoteProposalIdentity.quantityToken(2), '2');
      expect(QuoteProposalIdentity.quantityToken(2.0), '2');
      expect(QuoteProposalIdentity.quantityToken(2.5), '2.5');
      expect(QuoteProposalIdentity.quantityToken(0.5), '0.5');
    });

    test('mesma quantidade em representações diferentes é a mesma proposta', () {
      QuoteLineItem item(double quantity) => QuoteLineItem(
        name: 'DJ',
        unit: 'un',
        quantity: quantity,
        unitPriceCents: 80000,
        lineTotalCents: 80000,
      );

      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(items: [item(2)]),
          proposal(items: [item(2.0)]),
        ),
        isTrue,
      );
    });
  });

  group('normalização de texto', () {
    test('caixa e espaços não criam propostas diferentes', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(client: 'Maria Vitoria'),
          proposal(client: '  maria   vitoria  '),
        ),
        isTrue,
      );
    });

    test('conteúdo diferente continua diferente', () {
      expect(
        QuoteProposalIdentity.sameProposal(
          proposal(client: 'Maria Vitoria'),
          proposal(client: 'Maria Vitoria Silva'),
        ),
        isFalse,
      );
    });
  });

  group('identidade explícita da operação', () {
    test('nomeia a operação: repetir o mesmo id retoma o mesmo rascunho', () {
      expect(
        QuoteProposalIdentity.draftIdFor(proposal(), operationId: 'op-42'),
        QuoteProposalIdentity.draftIdFor(proposal(), operationId: 'op-42'),
      );
    });

    test('dois ids distintos separam propostas de campos idênticos', () {
      // Sem isto, duas propostas com todos os campos comerciais iguais seriam
      // indistinguíveis — e uma delas seria perdida como "repetição".
      expect(
        QuoteProposalIdentity.draftIdFor(proposal(), operationId: 'op-1'),
        isNot(QuoteProposalIdentity.draftIdFor(proposal(), operationId: 'op-2')),
      );
    });

    test('o id explícito vence a derivação', () {
      expect(
        QuoteProposalIdentity.draftIdFor(proposal(), operationId: 'op-1'),
        isNot(QuoteProposalIdentity.draftIdFor(proposal())),
      );
    });

    test('id explícito em branco cai na derivação', () {
      expect(
        QuoteProposalIdentity.draftIdFor(proposal(), operationId: '   '),
        QuoteProposalIdentity.draftIdFor(proposal()),
      );
    });
  });
}
