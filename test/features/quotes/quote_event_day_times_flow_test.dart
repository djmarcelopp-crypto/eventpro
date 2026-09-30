// CP-3.3 (v36) — horários por dia pela TELA do orçamento.
//
// Os testes de unidade provam a normalização e os de widget provam o editor.
// Falta a costura: a tela precisa carregar o modo do orçamento, oferecer o
// editor só quando faz sentido, congelar tudo em revisão e — o ponto mais
// delicado — continuar gravando os orçamentos antigos exatamente como antes.
import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/quotes/widgets/quote_event_day_times_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'quote_e2e_helpers.dart';
import 'quotes_test_helpers.dart';

/// Evento de dois dias, AINDA no formato legado (sem modo e sem linhas): é o
/// estado de todo orçamento anterior à v36.
Quote legacyMultiDayDraft({required String id}) {
  return buildRichQuoteAddDraft(id: id).copyWith(
    eventSnapshot: QuoteEventSnapshot(
      name: 'Congresso',
      type: 'Corporativo',
      date: DateTime(2026, 11, 7),
      endDate: DateTime(2026, 11, 8),
      startTime: '09:00',
      endTime: '18:00',
      venueName: 'Centro de Convenções',
      guestCount: 300,
    ),
  );
}

/// Evento de dois dias já programado POR DIA, com horários próprios.
Quote perDayApprovedDraft({required String id}) {
  return buildRichQuoteAddDraft(id: id).copyWith(
    eventSnapshot: QuoteEventSnapshot(
      name: 'Congresso',
      type: 'Corporativo',
      date: DateTime(2026, 11, 7),
      endDate: DateTime(2026, 11, 8),
      startTime: '09:00',
      endTime: '18:00',
      dayTimesMode: EventDayTimesMode.perDay,
      dayTimes: [
        QuoteEventDayTime(
          date: DateTime(2026, 11, 8),
          startTime: '10:00',
          endTime: '16:00',
        ),
      ],
      guestCount: 300,
    ),
  );
}

/// Evento de um dia — o caso em que a escolha não existe.
Quote singleDayDraft({required String id}) {
  return buildRichQuoteAddDraft(id: id).copyWith(
    eventSnapshot: QuoteEventSnapshot(
      name: 'Festa',
      date: DateTime(2026, 11, 7),
      startTime: '19:00',
      endTime: '23:00',
    ),
  );
}

void main() {
  // Cada teste recebe um orçamento próprio: a rota `/quotes/:id/edit` é a mesma
  // para qualquer id, e o harness reaproveita a árvore de elementos.
  var quoteSeq = 0;
  String nextId(String prefix) => '$prefix-${++quoteSeq}';

  Future<ProviderQuoteAccess> openEdit(
    WidgetTester tester,
    Quote draft,
  ) async {
    await pumpQuoteAppSeeded(tester, draft);
    final container = quoteTestContainer(tester);
    AppRouter.router.go(AppRoutes.quotesEdit(draft.id));
    await tester.pumpAndSettle();
    return ProviderQuoteAccess(container: container, quoteId: draft.id);
  }

  Future<void> tapMode(WidgetTester tester, String label) async {
    final finder = find.text(label);
    await scrollQuoteFormUntilVisible(tester, finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('compatibilidade — o orçamento antigo não muda', () {
    testWidgets('multi-dia legado abre em faixa contínua, sem lista de dias', (
      tester,
    ) async {
      useTallViewport(tester);
      final quote = legacyMultiDayDraft(id: nextId('quote-legacy-multiday'));
      await openEdit(tester, quote);

      expect(
        find.text(QuoteEventDayTimesEditor.continuousLabel),
        findsOneWidget,
        reason: 'sem modo gravado, o evento é um bloco de ponta a ponta',
      );
      expect(find.text(QuoteEventDayTimesEditor.perDayLabel), findsOneWidget);
      expect(
        find.byKey(const Key('quote_event_day_row_2026-11-07')),
        findsNothing,
        reason: 'a lista só existe no modo por dia',
      );
    });

    testWidgets('salvar o legado mantém modo nulo e ZERO linhas', (
      tester,
    ) async {
      useTallViewport(tester);
      final quote = legacyMultiDayDraft(id: nextId('quote-legacy-save'));
      final access = await openEdit(tester, quote);

      await tapQuoteSave(tester);

      final saved = access.quote;
      expect(
        saved.eventSnapshot.dayTimesMode,
        isNull,
        reason:
            'abrir e salvar um orçamento anterior à v36 não pode introduzir '
            'modo: o comportamento temporal dele tem que continuar idêntico',
      );
      expect(saved.eventSnapshot.dayTimes, isEmpty);
      expect(saved.eventSnapshot.endDate, DateTime(2026, 11, 8));
      expect(saved.eventSnapshot.startTime, '09:00');
      expect(saved.eventSnapshot.endTime, '18:00');
    });

    testWidgets('evento de um dia NÃO mostra o seletor', (tester) async {
      useTallViewport(tester);
      await openEdit(tester, singleDayDraft(id: nextId('quote-single-day')));

      expect(
        find.text(QuoteEventDayTimesEditor.continuousLabel),
        findsNothing,
        reason:
            'em um dia só, por dia e contínuo produzem o mesmo intervalo — a '
            'escolha seria ruído',
      );
    });
  });

  group('gravar a escolha', () {
    testWidgets('"Mesmo horário" grava por dia com zero linhas', (tester) async {
      useTallViewport(tester);
      final quote = legacyMultiDayDraft(id: nextId('quote-same-alldays'));
      final access = await openEdit(tester, quote);

      await tapMode(tester, QuoteEventDayTimesEditor.sameEveryDayLabel);
      expect(
        find.byKey(const Key('quote_event_day_row_2026-11-07')),
        findsNothing,
        reason: '"mesmo horário" não precisa de uma linha por dia',
      );

      await tapQuoteSave(tester);

      final saved = access.quote;
      expect(saved.eventSnapshot.dayTimesMode, EventDayTimesMode.perDay);
      expect(
        saved.eventSnapshot.dayTimes,
        isEmpty,
        reason:
            'o par global responde por todos os dias: zero linhas é o custo '
            'de "aplicar o mesmo horário a todos"',
      );
      expect(saved.eventSnapshot.startTime, '09:00');
      expect(saved.eventSnapshot.endTime, '18:00');
    });

    testWidgets('"Horário por dia" grava os dias ajustados', (tester) async {
      useTallViewport(tester);
      final quote = legacyMultiDayDraft(id: nextId('quote-per-day'));
      final access = await openEdit(tester, quote);

      await tapMode(tester, QuoteEventDayTimesEditor.perDayLabel);

      // Ajusta o segundo dia pelo caminho real: abre o seletor de horário e
      // confirma o horário sugerido.
      await tester.tap(
        find.byKey(const Key('quote_event_day_start_2026-11-08')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tapQuoteSave(tester);

      final saved = access.quote;
      expect(saved.eventSnapshot.dayTimesMode, EventDayTimesMode.perDay);
      expect(saved.eventSnapshot.dayTimes, hasLength(1));
      expect(
        saved.eventSnapshot.dayTimes.single.date,
        DateTime(2026, 11, 8),
        reason: 'só o dia ajustado ganha linha',
      );
      expect(saved.eventSnapshot.dayTimes.single.startTime, '09:00');
    });

    testWidgets('o modo escolhido volta ao reabrir a tela', (tester) async {
      useTallViewport(tester);
      final quote = perDayApprovedDraft(id: nextId('quote-reopen'));
      await openEdit(tester, quote);

      expect(
        find.byKey(const Key('quote_event_day_row_2026-11-08')),
        findsOneWidget,
        reason: 'o orçamento tem modo por dia: a lista precisa abrir visível',
      );
      final field = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const Key('quote_event_day_start_2026-11-08')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(field.controller!.text, '10:00');
    });
  });

  group('modo revisão — horários por dia congelados', () {
    testWidgets('a lista aparece, travada, no orçamento aprovado', (
      tester,
    ) async {
      useTallViewport(tester);
      final quote = perDayApprovedDraft(id: nextId('quote-revision-locked'));
      await pumpQuoteAppSeeded(tester, quote);
      final container = quoteTestContainer(tester);
      await transitionQuoteTo(container, quote.id, QuoteStatus.sent);
      await transitionQuoteTo(container, quote.id, QuoteStatus.approved);

      AppRouter.router.go(AppRoutes.quotesEdit(quote.id));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('quote_event_day_row_2026-11-08')),
        findsOneWidget,
        reason: 'em revisão o operador precisa conferir a programação',
      );
      final start = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const Key('quote_event_day_start_2026-11-08')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(start.enabled, isFalse, reason: 'horário não é dado cadastral');
    });

    testWidgets('corrigir o homenageado não toca nos horários por dia', (
      tester,
    ) async {
      useTallViewport(tester);
      final quote = perDayApprovedDraft(id: nextId('quote-revision-save'));
      await pumpQuoteAppSeeded(tester, quote);
      final container = quoteTestContainer(tester);
      await transitionQuoteTo(container, quote.id, QuoteStatus.sent);
      await transitionQuoteTo(container, quote.id, QuoteStatus.approved);

      AppRouter.router.go(AppRoutes.quotesEdit(quote.id));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('quote_event_honoree_field')),
        'Ana Beatriz',
      );
      await tester.pumpAndSettle();
      await tapQuoteSave(tester);

      final saved = container.read(quotesProvider.notifier).findById(quote.id)!;
      expect(saved.eventSnapshot.honoreeName, 'Ana Beatriz');
      expect(
        saved.eventSnapshot.dayTimesMode,
        EventDayTimesMode.perDay,
        reason: 'o modo é temporal: o congelamento tem que preservá-lo',
      );
      expect(saved.eventSnapshot.dayTimes, hasLength(1));
      expect(saved.eventSnapshot.dayTimes.single.startTime, '10:00');
      expect(saved.eventSnapshot.dayTimes.single.endTime, '16:00');
      // Só o homenageado entra no registro de alterações.
      expect(
        {
          for (final change in saved.revisionChanges)
            change.fieldName: (change.beforeValue, change.afterValue),
        },
        {'honoreeName': (null, 'Ana Beatriz')},
      );
    });
  });
}

/// O orçamento persistido, no container do teste.
class ProviderQuoteAccess {
  ProviderQuoteAccess({required this.container, required this.quoteId});

  final ProviderContainer container;
  final String quoteId;

  Quote get quote =>
      container.read(quotesProvider.notifier).findById(quoteId)!;
}
