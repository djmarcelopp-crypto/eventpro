import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

void main() {
  testWidgets('shows empty state when there are no contracts', (tester) async {
    await pumpContractsApp(tester);

    // Estado vazio LIMPO: sem resumo e sem filtros — ícone, mensagem curta e
    // um CTA central, como nas demais telas de módulo.
    expect(find.text('Nenhum contrato ainda'), findsOneWidget);
    expect(find.byKey(const Key('contract_summary_draft')), findsNothing);
  });

  testWidgets('shows summary cards and contract list', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.draft,
        ),
        buildTestContract(
          id: 'c-2',
          contractNumber: 'CTR-2026-0002',
          status: ContractStatus.sent,
          generatedAt: DateTime(2026, 1, 2),
          sentAt: DateTime(2026, 1, 3),
        ),
      ],
    );

    expect(find.byKey(const Key('contract_summary_draft')), findsOneWidget);
    expect(find.byKey(const Key('contract_summary_sent')), findsOneWidget);
    expect(find.byKey(const Key('contracts_scroll')), findsOneWidget);
    expect(find.text('CTR-2026-0001'), findsOneWidget);
    expect(find.text('CTR-2026-0002'), findsOneWidget);
  });

  testWidgets('filters contracts by number query', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(id: 'c-1', contractNumber: 'CTR-2026-0001'),
        buildTestContract(id: 'c-2', contractNumber: 'CTR-2026-0099'),
      ],
    );

    await tester.enterText(
      find.byKey(const Key('contract_filter_number')),
      '0099',
    );
    await tester.pumpAndSettle();

    expect(find.text('CTR-2026-0099'), findsOneWidget);
    expect(find.text('CTR-2026-0001'), findsNothing);
  });

  testWidgets('opens templates screen from contracts list', (tester) async {
    await pumpContractsApp(tester);

    await tester.tap(find.byKey(const Key('contract_templates_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Modelos'), findsWidgets);
    expect(find.text('Padrão'), findsOneWidget);
  });

  testWidgets('opens contract detail from list item', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('contract_detail_card')), findsOneWidget);
    expect(find.text('CTR-2026-0001'), findsWidgets);
  });

  testWidgets('cancels contract via detail screen', (tester) async {
    final container = await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('contract_detail_cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract_detail_cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract_cancel_confirm')));
    await tester.pumpAndSettle();

    final contracts = container.read(contractProvider).value!;
    expect(contracts.single.status, ContractStatus.cancelled);
  });

  testWidgets('shows origin quote number on contract cards', (tester) async {
    final now = DateTime(2026, 7, 13, 10);
    final quote = Quote(
      id: 'quote-1',
      number: 'ORC-2026-0016',
      status: QuoteStatus.approved,
      clientSnapshot: const QuoteClientSnapshot(
        sourceClientId: 'client-1',
        type: QuoteClientType.company,
        displayName: 'Marcelo PP Produções',
      ),
      eventSnapshot: QuoteEventSnapshot(
        name: 'Festa Corporativa',
        date: DateTime(2026, 9, 20),
      ),
      items: const [],
      subtotalCents: 0,
      discountCents: 0,
      freightCents: 0,
      totalCents: 890000,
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

    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
      quotes: [quote],
    );

    expect(find.text('Marcelo PP Produções'), findsOneWidget);
    expect(find.text('Festa Corporativa'), findsOneWidget);
    expect(find.textContaining('Origem: ORC-2026-0016'), findsOneWidget);
    expect(find.textContaining('R\$ 8.900,00'), findsOneWidget);
  });

  testWidgets('empty state opens approved-quote picker to generate contract', (
    tester,
  ) async {
    await pumpContractsApp(tester, quotes: [buildTestQuote(id: 'quote-1')]);

    expect(find.text('Nenhum contrato ainda'), findsOneWidget);
    await tester.tap(find.byKey(const Key('contracts_empty_generate_button')));
    await tester.pumpAndSettle();

    expect(find.text('Gerar contrato'), findsWidgets);
    expect(
      find.byKey(const Key('approved_quote_generate_quote-1')),
      findsOneWidget,
    );
  });

  testWidgets(
    'appbar generate button opens picker with eligible approved quotes',
    (tester) async {
      await pumpContractsApp(
        tester,
        quotes: [buildTestQuote(id: 'quote-approved')],
      );

      await tester.tap(find.byKey(const Key('contract_generate_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('approved_quote_generate_quote-approved')),
        findsOneWidget,
      );
    },
  );

  testWidgets('picker excludes approved quotes that already have an active '
      'contract', (tester) async {
    final now = DateTime(2026, 7, 17, 12);
    final occupedQuote = buildTestQuote(id: 'quote-occupied');

    await pumpContractsApp(
      tester,
      quotes: [
        occupedQuote,
        buildTestQuote(id: 'quote-eligible'),
      ],
      contracts: [
        buildTestContract(
          id: 'c-occupied',
          quoteId: 'quote-occupied',
          status: ContractStatus.generated,
          generatedAt: now,
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('contract_generate_button')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('approved_quote_generate_quote-occupied')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('approved_quote_generate_quote-eligible')),
      findsOneWidget,
    );
  });

  testWidgets('generating from the picker creates a contract immediately', (
    tester,
  ) async {
    final container = await pumpContractsApp(
      tester,
      quotes: [buildTestQuote(id: 'quote-1')],
    );

    await tester.tap(find.byKey(const Key('contract_generate_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('approved_quote_generate_quote-1')));
    await tester.pumpAndSettle();

    // Diálogo de modelo é aberto; confirmar a geração.
    expect(
      find.byKey(const Key('approved_quote_pick_confirm')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('approved_quote_pick_confirm')));
    await tester.pumpAndSettle();

    // O contrato foi persistido e a lista global passou a contemplá-lo.
    final contracts = container.read(contractProvider).value!;
    expect(contracts, hasLength(1));
    expect(contracts.single.quoteId, 'quote-1');
    expect(contracts.single.status, ContractStatus.generated);

    // Feedback de sucesso, fechamento do picker e atualização da lista.
    expect(find.text('Contrato gerado com sucesso'), findsOneWidget);
    expect(find.textContaining('CTR-2026-'), findsOneWidget);
    expect(find.text('Contratos'), findsOneWidget);
  });

  testWidgets(
    'generate button reports when there are no eligible approved quotes',
    (tester) async {
      await pumpContractsApp(
        tester,
        quotes: [buildTestQuote(id: 'quote-1', status: QuoteStatus.sent)],
      );

      await tester.tap(find.byKey(const Key('contract_generate_button')));
      await tester.pumpAndSettle();

      // Nenhum orçamento aprovado elegível → aviso claro (sem erro engolido).
      expect(
        find.text('Não há orçamentos aprovados sem contrato ativo no momento.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'generate button opens picker even when quotesProvider is not hydrated '
    '(reads real repository)',
    (tester) async {
      // Regressão real (Beta): o botão "Gerar contrato" dependia do estado
      // efêmero do `quotesProvider`, que inicia vazio e só é hidratado no
      // bootstrap. Se a tela Contratos é aberta sem os orçamentos hidratados,
      // `eligible` ficava vazio e nada era criado. A correção lê a fonte real
      // (`quoteRepositoryProvider.listAll()`), independente do `quotesProvider`.
      final container = await pumpContractsApp(
        tester,
        quotes: [buildTestQuote(id: 'quote-1')],
        hydrateQuotes: false,
      );

      // Garante que o quotesProvider NÃO está hidratado (volta a estado vazio).
      expect(container.read(quotesProvider), isEmpty);

      await tester.tap(find.byKey(const Key('contract_generate_button')));
      await tester.pumpAndSettle();

      // O picker deve abrir e mostrar o orçamento aprovado do repositório real,
      // mesmo com o `quotesProvider` vazio.
      expect(
        find.byKey(const Key('approved_quote_generate_quote-1')),
        findsOneWidget,
      );
      expect(
        find.text('Não há orçamentos aprovados sem contrato ativo no momento.'),
        findsNothing,
      );
    },
  );
}
