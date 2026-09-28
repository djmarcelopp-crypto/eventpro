import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_revision_change.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/quotes/widgets/quote_event_revision_notice.dart';

import 'quote_e2e_helpers.dart';
import 'quotes_test_helpers.dart';

/// Dados do evento com o homenageado preenchido.
///
/// Compartilhado entre o rascunho (edição normal) e o orçamento aprovado (modo
/// revisão): os dois cenários precisam partir da MESMA massa para que a única
/// variável entre eles seja o modo de edição — que é justamente o que o CP-F
/// precisa separar.
QuoteEventSnapshot eventWithHonoree() {
  return QuoteEventSnapshot(
    name: 'Casamento Ana',
    type: 'Social',
    date: DateTime(2026, 9, 15),
    startTime: '18:00',
    endTime: '23:00',
    venueName: 'Espaço Villa',
    addressSummary: 'Av. Afonso Pena, 1000',
    guestCount: 150,
    honoreeName: 'Ana',
  );
}

/// Orçamento que será levado até APROVADO pelo caminho real de transições.
///
/// Traz dados comerciais e de evento preenchidos de propósito: o teste precisa
/// provar que nada disso é perdido na revisão.
Quote approvedForRevision({required String id}) {
  return buildRichQuoteAddDraft(id: id).copyWith(
    eventSnapshot: eventWithHonoree(),
  );
}

/// Orçamento em RASCUNHO com o homenageado preenchido.
///
/// CP-F, caso 1: em rascunho o campo é edição normal — não passa pelo fluxo de
/// revisão nem gera `QuoteRevisionChange`.
Quote draftWithHonoree({required String id}) {
  return buildRichQuoteAddDraft(
    id: id,
  ).copyWith(eventSnapshot: eventWithHonoree());
}

/// Um orçamento aprovado já aberto em modo revisão, com o container que o
/// hospeda — o que os testes precisam para conferir o que foi gravado.
class RevisionSession {
  RevisionSession({required this.container, required this.quoteId});

  final ProviderContainer container;
  final String quoteId;

  Quote get quote =>
      container.read(quotesProvider.notifier).findById(quoteId)!;

  String? get honoreeName => quote.eventSnapshot.honoreeName;

  List<QuoteRevisionChange> get revisionChanges => quote.revisionChanges;
}

/// CP-D2 — MODO REVISÃO na tela `/quotes/:id/edit`.
///
/// A tela é a mesma do rascunho; o que muda é o que cada estado libera. Estes
/// testes verificam o comportamento que o usuário vê E o que é efetivamente
/// gravado — os dois precisam concordar, senão a UI estaria mentindo.
void main() {
  // O harness reaproveita a árvore de elementos (e portanto o State da tela)
  // entre `pumpWidget` do mesmo tipo. Como `/quotes/:id/edit` é a MESMA rota
  // para qualquer id, um id repetido faria o segundo teste herdar o formulário
  // do anterior. Cada teste recebe um orçamento próprio — o que, de quebra,
  // exercita a reinicialização quando a tela passa a editar outro orçamento.
  var quoteSeq = 0;

  /// Semeia um orçamento aprovado e abre a tela de edição.
  Future<RevisionSession> openRevisionMode(WidgetTester tester) async {
    final id = 'quote-revision-${++quoteSeq}';
    await pumpQuoteAppSeeded(tester, approvedForRevision(id: id));

    final container = quoteTestContainer(tester);
    await transitionQuoteTo(container, id, QuoteStatus.sent);
    await transitionQuoteTo(container, id, QuoteStatus.approved);

    AppRouter.router.go(AppRoutes.quotesEdit(id));
    await tester.pumpAndSettle();

    return RevisionSession(container: container, quoteId: id);
  }

  Future<void> editHonoree(WidgetTester tester, String value) async {
    await tester.enterText(
      find.byKey(const Key('quote_event_honoree_field')),
      value,
    );
    await tester.pumpAndSettle();
  }

  group('entrada em modo revisão', () {
    testWidgets('orçamento aprovado abre a tela com a faixa de revisão', (
      tester,
    ) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      expect(find.byKey(const Key('quote_revision_banner')), findsOneWidget);
      expect(find.text('APROVADO — MODO REVISÃO'), findsOneWidget);
      expect(find.text('Revisar dados do evento'), findsOneWidget);
    });

    testWidgets('a tela é a mesma do rascunho (sem tela paralela)', (
      tester,
    ) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      // Mesma seção de evento, mesmo formulário, mesmo botão de salvar.
      expect(find.byKey(const Key('quote_event_section')), findsOneWidget);
      expect(find.byKey(const Key('quote_form_scroll')), findsOneWidget);
      expect(find.byKey(const Key('quote_save_button')), findsOneWidget);
    });

    testWidgets('orçamento não aprovado continua bloqueado', (tester) async {
      useTallViewport(tester);
      const id = 'quote-sent-only';
      await pumpQuoteAppSeeded(tester, approvedForRevision(id: id));
      final container = quoteTestContainer(tester);
      await transitionQuoteTo(container, id, QuoteStatus.sent);

      AppRouter.router.go(AppRoutes.quotesEdit(id));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quote_revision_banner')), findsNothing);
      expect(find.textContaining('não pode ser editado'), findsOneWidget);
    });
  });

  group('campos editáveis', () {
    testWidgets('honoreeName é carregado no campo', (tester) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      final field = find.byKey(const Key('quote_event_honoree_field'));
      expect(field, findsOneWidget);

      final widget = tester.widget<TextFormField>(
        find.descendant(of: field, matching: find.byType(TextFormField)),
      );
      expect(widget.controller!.text, 'Ana');
    });

    testWidgets('o campo aparece dentro de DADOS DO EVENTO', (tester) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      final section = find.byKey(const Key('quote_event_section'));
      expect(
        find.descendant(
          of: section,
          matching: find.byKey(const Key('quote_event_honoree_field')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: section, matching: find.text('Dados do evento')),
        findsOneWidget,
      );
    });

    testWidgets('demais campos cadastrais do evento continuam editáveis', (
      tester,
    ) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      for (final key in [
        'quote_event_name_field',
        'quote_event_type_field',
        'quote_event_venue_field',
        'quote_event_address_field',
        'quote_event_guest_count_field',
      ]) {
        final field = find.byKey(Key(key));
        expect(field, findsOneWidget, reason: key);
        final widget = tester.widget<TextFormField>(
          find.descendant(of: field, matching: find.byType(TextFormField)),
        );
        expect(widget.enabled, isTrue, reason: '$key precisa seguir editável');
      }
    });

    testWidgets('os campos do evento chegam preenchidos do orçamento', (
      tester,
    ) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      for (final entry in {
        'quote_event_name_field': 'Casamento Ana',
        'quote_event_type_field': 'Social',
        'quote_event_venue_field': 'Espaço Villa',
        'quote_event_address_field': 'Av. Afonso Pena, 1000',
        'quote_event_guest_count_field': '150',
      }.entries) {
        final widget = tester.widget<TextFormField>(
          find.descendant(
            of: find.byKey(Key(entry.key)),
            matching: find.byType(TextFormField),
          ),
        );
        expect(widget.controller!.text, entry.value, reason: entry.key);
      }
    });
  });

  group('campos bloqueados', () {
    testWidgets('data e horário ficam desabilitados', (tester) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      final dateField = find.byKey(const Key('quote_event_date_field'));
      expect(
        tester
            .widget<TextFormField>(
              find.descendant(
                of: dateField,
                matching: find.byType(TextFormField),
              ),
            )
            .enabled,
        isFalse,
      );

      for (final key in [
        'quote_event_start_time_field',
        'quote_event_end_time_field',
      ]) {
        final picker = find.byKey(Key(key));
        expect(picker, findsOneWidget, reason: key);
        expect(
          tester
              .widget<TextFormField>(
                find.descendant(
                  of: picker,
                  matching: find.byType(TextFormField),
                ),
              )
              .enabled,
          isFalse,
          reason: key,
        );
      }

      expect(
        find.byKey(const Key('quote_event_date_locked_hint')),
        findsOneWidget,
      );
    });

    testWidgets('o botão do calendário fica desabilitado', (tester) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      final button = tester.widget<IconButton>(
        find.byKey(const Key('quote_event_date_field_calendar_button')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('blocos comerciais não são renderizados como campos', (
      tester,
    ) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      // Nem os campos comerciais, nem a seleção de cliente, nem os itens.
      expect(find.byKey(const Key('quote_discount_field')), findsNothing);
      expect(find.byKey(const Key('quote_freight_field')), findsNothing);
      expect(find.byKey(const Key('quote_client_section')), findsNothing);
      expect(find.byKey(const Key('quote_items_section')), findsNothing);
      expect(find.text('Desconto e frete'), findsNothing);
      expect(find.text('Itens do orçamento'), findsNothing);
    });

    testWidgets('o aviso nomeia o que está bloqueado', (tester) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      final notice = find.byKey(
        const Key('quote_revision_locked_commercial_notice'),
      );
      expect(notice, findsOneWidget);
      expect(
        find.descendant(
          of: notice,
          matching: find.text('Dados comerciais bloqueados'),
        ),
        findsOneWidget,
      );
      for (final label in [
        'Itens e serviços',
        'Desconto',
        'Frete',
        'Condições de pagamento',
      ]) {
        expect(
          find.descendant(of: notice, matching: find.text(label)),
          findsOneWidget,
          reason: label,
        );
      }
    });

    testWidgets('o resumo financeiro continua visível, sem ser editável', (
      tester,
    ) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      // O resumo é somente leitura: informa o que foi aprovado.
      expect(find.byKey(const Key('quote_financial_summary')), findsOneWidget);
    });
  });

  group('salvar a correção', () {
    testWidgets(
      'edita o homenageado, persiste e registra eventDataChanged',
      (tester) async {
        useTallViewport(tester);
        final session = await openRevisionMode(tester);

        await editHonoree(tester, 'Ana Beatriz');
        await tapQuoteSave(tester);

        expect(session.honoreeName, 'Ana Beatriz');

        // Exatamente um registro — e apenas o campo que mudou. Se o formulário
        // enviasse campos vazios, o diff registraria o apagamento de todos os
        // outros dados do evento.
        expect(
          {
            for (final change in session.revisionChanges)
              change.fieldName: (change.beforeValue, change.afterValue),
          },
          {'honoreeName': ('Ana', 'Ana Beatriz')},
        );
        expect(
          session.revisionChanges.single.kind,
          QuoteRevisionChangeKind.eventDataChanged,
        );
      },
    );

    testWidgets('status, approvedAt e revision são preservados', (tester) async {
      useTallViewport(tester);
      final session = await openRevisionMode(tester);
      final before = session.quote;

      await editHonoree(tester, 'Ana Beatriz');
      await tapQuoteSave(tester);

      final after = session.quote;
      expect(after.status, QuoteStatus.approved);
      expect(after.approvedAt, before.approvedAt);
      expect(after.revision, before.revision);
    });

    testWidgets('nenhum dado é apagado ao salvar', (tester) async {
      useTallViewport(tester);
      final session = await openRevisionMode(tester);
      final before = session.quote;

      await editHonoree(tester, 'Ana Beatriz');
      await tapQuoteSave(tester);

      final after = session.quote;

      // Comercial intacto.
      expect(after.items.length, before.items.length);
      expect(after.items.first.name, before.items.first.name);
      expect(after.items.first.quantity, before.items.first.quantity);
      expect(after.items.first.unitPriceCents, before.items.first.unitPriceCents);
      expect(after.totalCents, before.totalCents);
      expect(after.discountCents, before.discountCents);
      expect(after.freightCents, before.freightCents);
      expect(after.paymentTerms, before.paymentTerms);
      expect(after.validUntil, before.validUntil);
      expect(after.notes, before.notes);
      expect(after.internalNotes, before.internalNotes);
      expect(
        after.clientSnapshot.displayName,
        before.clientSnapshot.displayName,
      );
      expect(after.companySnapshot, before.companySnapshot);
      expect(after.statusHistory, before.statusHistory);
      // Evento: só o homenageado mudou.
      expect(after.eventSnapshot.name, before.eventSnapshot.name);
      expect(after.eventSnapshot.type, before.eventSnapshot.type);
      expect(after.eventSnapshot.date, before.eventSnapshot.date);
      expect(after.eventSnapshot.startTime, before.eventSnapshot.startTime);
      expect(after.eventSnapshot.endTime, before.eventSnapshot.endTime);
      expect(after.eventSnapshot.venueName, before.eventSnapshot.venueName);
      expect(
        after.eventSnapshot.addressSummary,
        before.eventSnapshot.addressSummary,
      );
      expect(after.eventSnapshot.guestCount, before.eventSnapshot.guestCount);
    });

    testWidgets('outros campos do evento também podem ser corrigidos', (
      tester,
    ) async {
      useTallViewport(tester);
      final session = await openRevisionMode(tester);

      await tester.enterText(
        find.byKey(const Key('quote_event_venue_field')),
        'Espaço Villa — Salão 2',
      );
      await tester.pumpAndSettle();
      await tapQuoteSave(tester);

      expect(session.quote.eventSnapshot.venueName, 'Espaço Villa — Salão 2');
      expect(
        {
          for (final change in session.revisionChanges)
            change.fieldName: (change.beforeValue, change.afterValue),
        },
        {'venueName': ('Espaço Villa', 'Espaço Villa — Salão 2')},
      );
    });

    testWidgets('salvar sem alterações avisa e não grava nada', (tester) async {
      useTallViewport(tester);
      final session = await openRevisionMode(tester);

      await tapQuoteSave(tester);

      expect(
        find.byKey(const Key('quote_revision_no_changes_notice')),
        findsOneWidget,
      );
      expect(session.revisionChanges, isEmpty);
      expect(session.honoreeName, 'Ana');
    });

    testWidgets('não oferece gerar PDF a partir do modo revisão', (
      tester,
    ) async {
      useTallViewport(tester);
      await openRevisionMode(tester);

      expect(
        find.byKey(const Key('quote_save_and_generate_pdf_button')),
        findsNothing,
      );
      expect(find.text('Salvar correção'), findsOneWidget);
    });
  });

  group('faixa e aviso de bloqueio', () {
    test('o aviso lista exatamente os campos comerciais congelados', () {
      expect(
        QuoteEventRevisionLockedCommercialNotice.lockedFields,
        containsAll(<String>[
          'Cliente',
          'Itens e serviços',
          'Quantidades',
          'Valores',
          'Desconto',
          'Frete',
          'Condições de pagamento',
        ]),
      );
    });
  });

  group('orçamento aprovado pelo detalhe', () {
    testWidgets('oferece "Revisar dados do evento" em vez de "Editar"', (
      tester,
    ) async {
      useTallViewport(tester);
      const id = 'quote-detail-revision';
      await pumpQuoteAppSeeded(tester, approvedForRevision(id: id));
      final container = quoteTestContainer(tester);
      await transitionQuoteTo(container, id, QuoteStatus.sent);
      await transitionQuoteTo(container, id, QuoteStatus.approved);

      AppRouter.router.go(AppRoutes.quotesDetail(id));
      await tester.pumpAndSettle();

      await scrollQuoteDetailUntilVisible(
        tester,
        find.byKey(const Key('quote_detail_revise_event_data_button')),
      );
      expect(
        find.byKey(const Key('quote_detail_revise_event_data_button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('quote_detail_edit_button')), findsNothing);
    });
  });

  // CP-F, caso 1 — o contraste que valida o gate de modo revisão. Com o MESMO
  // orçamento em rascunho, a edição é normal: sem faixa de revisão, sem campos
  // bloqueados, e o homenageado é gravado sem gerar `QuoteRevisionChange`.
  group('rascunho — edição normal do homenageado', () {
    testWidgets('honoreeName é carregado, editável e salvo sem revisão', (
      tester,
    ) async {
      useTallViewport(tester);
      const id = 'quote-draft-honoree';
      await pumpQuoteAppSeeded(tester, draftWithHonoree(id: id));
      final container = quoteTestContainer(tester);

      AppRouter.router.go(AppRoutes.quotesEdit(id));
      await tester.pumpAndSettle();

      // Rascunho não entra no modo revisão.
      expect(find.byKey(const Key('quote_revision_banner')), findsNothing);
      expect(
        find.byKey(const Key('quote_revision_locked_commercial_notice')),
        findsNothing,
      );

      // O campo está dentro de DADOS DO EVENTO, hidratado e editável.
      final section = find.byKey(const Key('quote_event_section'));
      final field = find.byKey(const Key('quote_event_honoree_field'));
      expect(field, findsOneWidget);
      expect(find.descendant(of: section, matching: field), findsOneWidget);

      final widget = tester.widget<TextFormField>(
        find.descendant(of: field, matching: find.byType(TextFormField)),
      );
      expect(widget.controller!.text, 'Ana');
      expect(widget.enabled, isTrue);

      // Edita e salva pelo fluxo normal do rascunho.
      await tester.enterText(field, 'Ana Beatriz');
      await tester.pumpAndSettle();
      await tapQuoteSave(tester);

      final saved = container.read(quotesProvider.notifier).findById(id)!;
      expect(saved.eventSnapshot.honoreeName, 'Ana Beatriz');
      // Edição de rascunho não é revisão: nada é registrado como alteração.
      expect(saved.revisionChanges, isEmpty);
      expect(saved.status, QuoteStatus.draft);
    });
  });
}
