// CP-3.3 (v36) — o editor da forma temporal do evento.
//
// O teste monta o editor dentro de um harness que guarda o rascunho, como a
// tela do orçamento faz. Isso permite afirmar as duas coisas que importam: o que
// o operador VÊ e o que o formulário EMITE — se os dois divergirem, a tela está
// mentindo sobre o que será gravado.
import 'package:eventpro/features/quotes/utils/quote_event_day_times_draft.dart';
import 'package:eventpro/features/quotes/widgets/quote_event_day_times_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day7 = DateTime(2026, 11, 7);
  final day8 = DateTime(2026, 11, 8);
  final day9 = DateTime(2026, 11, 9);
  final threeDays = [day7, day8, day9];

  final harnessKey = GlobalKey<_EditorHarnessState>();

  Future<void> pumpEditor(
    WidgetTester tester, {
    required List<DateTime> days,
    QuoteEventDayTimesDraft draft = QuoteEventDayTimesDraft.continuous,
    String defaultStart = '09:00',
    String defaultEnd = '18:00',
    bool enabled = true,
    Size size = const Size(800, 1400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _EditorHarness(
        key: harnessKey,
        days: days,
        initialDraft: draft,
        defaultStartText: defaultStart,
        defaultEndText: defaultEnd,
        enabled: enabled,
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder fieldOf(String key) => find.byKey(Key(key));

  /// Remonta o harness com OUTRA faixa de dias, preservando o State — é o que a
  /// tela faz quando a data final do evento muda. O `initialDraft` é ignorado
  /// de propósito na remontagem: o rascunho vivo é o do State, e é justamente
  /// ele que estes testes querem observar atravessando a troca de faixa.
  Future<void> repumpWithDays(
    WidgetTester tester,
    List<DateTime> days, {
    String defaultStart = '09:00',
    String defaultEnd = '18:00',
  }) {
    return pumpEditor(
      tester,
      days: days,
      defaultStart: defaultStart,
      defaultEnd: defaultEnd,
    );
  }

  String? textOf(WidgetTester tester, String key) {
    return tester
        .widget<TextFormField>(
          find.descendant(of: fieldOf(key), matching: find.byType(TextFormField)),
        )
        .controller
        ?.text;
  }

  bool enabledOf(WidgetTester tester, String key) {
    return tester
        .widget<TextFormField>(
          find.descendant(of: fieldOf(key), matching: find.byType(TextFormField)),
        )
        .enabled;
  }

  group('evento de um dia — nada a escolher', () {
    testWidgets('o editor não renderiza nada', (tester) async {
      await pumpEditor(tester, days: [day7]);

      expect(
        fieldOf('quote_event_day_times_mode'),
        findsNothing,
        reason:
            'por dia em um único dia produz o mesmo intervalo que o contínuo; '
            'mostrar a escolha sugeriria uma diferença que não existe',
      );
      expect(fieldOf('quote_event_day_row_2026-11-07'), findsNothing);
    });

    testWidgets('sem data também não renderiza', (tester) async {
      await pumpEditor(tester, days: const []);

      expect(fieldOf('quote_event_day_times_mode'), findsNothing);
    });
  });

  group('seletor de forma temporal', () {
    testWidgets('multi-dia abre em "Faixa contínua", sem lista de dias', (
      tester,
    ) async {
      await pumpEditor(tester, days: threeDays);

      expect(fieldOf('quote_event_day_times_mode'), findsOneWidget);
      expect(
        find.text(QuoteEventDayTimesEditor.continuousLabel),
        findsOneWidget,
      );
      expect(
        fieldOf('quote_event_day_row_2026-11-07'),
        findsNothing,
        reason: 'o default é o legado: um bloco de ponta a ponta',
      );
    });

    testWidgets('escolher "Horário por dia" revela uma linha por dia', (
      tester,
    ) async {
      await pumpEditor(tester, days: threeDays);

      await tester.tap(find.text(QuoteEventDayTimesEditor.perDayLabel));
      await tester.pumpAndSettle();

      for (final day in threeDays) {
        expect(
          fieldOf('quote_event_day_row_${_key(day)}'),
          findsOneWidget,
          reason: 'o dia ${_key(day)} precisa ter a sua linha',
        );
      }
      expect(harnessKey.currentState!.draft.choice, QuoteEventDayTimesChoice.perDay);
    });

    testWidgets('15 dias rendem 15 linhas — qualquer quantidade', (
      tester,
    ) async {
      final days = [
        for (var i = 1; i <= 15; i++) DateTime(2026, 11, i),
      ];
      await pumpEditor(tester, days: days, size: const Size(800, 3000));

      await tester.tap(find.text(QuoteEventDayTimesEditor.perDayLabel));
      await tester.pumpAndSettle();

      for (final day in days) {
        expect(fieldOf('quote_event_day_row_${_key(day)}'), findsOneWidget);
      }
      expect(fieldOf('quote_event_day_row_2026-11-16'), findsNothing);
    });

    testWidgets('escolher "Mesmo horário" esconde a lista sem perder ajustes', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00'),
      );

      expect(fieldOf('quote_event_day_row_${_key(day8)}'), findsOneWidget);

      await tester.tap(find.text(QuoteEventDayTimesEditor.sameEveryDayLabel));
      await tester.pumpAndSettle();

      expect(fieldOf('quote_event_day_row_${_key(day8)}'), findsNothing);
      expect(
        harnessKey.currentState!.draft.overrideFor(day8)?.startTime,
        '10:00',
        reason:
            'as linhas são preservadas: tocar em "mesmo horário" por engano não '
            'pode apagar a programação do congresso',
      );
    });

    testWidgets('em tela estreita o seletor vira dropdown', (tester) async {
      await pumpEditor(tester, days: threeDays, size: const Size(360, 1400));

      expect(
        fieldOf('quote_event_day_times_mode_dropdown'),
        findsOneWidget,
      );
      expect(fieldOf('quote_event_day_times_mode'), findsNothing);
    });
  });

  group('linhas de dia — herança e horário próprio', () {
    testWidgets('o dia sem ajuste mostra o par global e se diz "padrão"', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ),
      );

      expect(textOf(tester, 'quote_event_day_start_${_key(day7)}'), '09:00');
      expect(textOf(tester, 'quote_event_day_end_${_key(day7)}'), '18:00');
      expect(find.text('padrão'), findsNWidgets(3));
      expect(
        fieldOf('quote_event_day_clear_start_${_key(day7)}'),
        findsNothing,
        reason: 'não há ajuste a limpar',
      );
    });

    testWidgets('o dia ajustado mostra o horário próprio e se diz "próprio"', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00').setEndTime(day8, '16:00'),
      );

      expect(textOf(tester, 'quote_event_day_start_${_key(day8)}'), '10:00');
      expect(textOf(tester, 'quote_event_day_end_${_key(day8)}'), '16:00');
      expect(find.text('próprio'), findsOneWidget);
      expect(find.text('padrão'), findsNWidgets(2));
    });

    testWidgets('a herança é POR CAMPO: só o início ajustado muda', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00'),
      );

      expect(textOf(tester, 'quote_event_day_start_${_key(day8)}'), '10:00');
      expect(
        textOf(tester, 'quote_event_day_end_${_key(day8)}'),
        '18:00',
        reason: 'o término não foi ajustado, então segue o global',
      );
    });

    testWidgets('mudar o horário global acompanha os dias sem ajuste', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00'),
        defaultStart: '08:00',
        defaultEnd: '20:00',
      );

      expect(textOf(tester, 'quote_event_day_start_${_key(day7)}'), '08:00');
      expect(
        textOf(tester, 'quote_event_day_start_${_key(day8)}'),
        '10:00',
        reason: 'o dia ajustado não acompanha o global — é justamente o ponto',
      );
    });

    testWidgets('o botão de limpar devolve o dia ao padrão', (tester) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00').setEndTime(day8, '16:00'),
      );

      await tester.tap(fieldOf('quote_event_day_clear_start_${_key(day8)}'));
      await tester.pumpAndSettle();

      expect(
        harnessKey.currentState!.draft.overrideFor(day8)?.startTime,
        isNull,
      );
      expect(
        harnessKey.currentState!.draft.overrideFor(day8)?.endTime,
        '16:00',
        reason: 'limpar um campo não pode limpar o outro',
      );
      expect(textOf(tester, 'quote_event_day_start_${_key(day8)}'), '09:00');
    });

    testWidgets('limpar os dois campos volta a legenda para "padrão"', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00').setEndTime(day8, '16:00'),
      );

      await tester.tap(fieldOf('quote_event_day_clear_start_${_key(day8)}'));
      await tester.pumpAndSettle();
      await tester.tap(fieldOf('quote_event_day_clear_end_${_key(day8)}'));
      await tester.pumpAndSettle();

      expect(harnessKey.currentState!.draft.hasOverrideFor(day8), isFalse);
      expect(find.text('próprio'), findsNothing);
      expect(find.text('padrão'), findsNWidgets(3));
    });

    testWidgets('confirmar o horário sugerido cria o horário próprio do dia', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ),
      );

      await tester.tap(fieldOf('quote_event_day_start_${_key(day8)}'));
      await tester.pumpAndSettle();

      // O seletor abre já no horário efetivo (o herdado); confirmar sem mexer
      // grava esse horário como próprio do dia — que é o gesto de "este dia é
      // diferente, deixa eu fixar".
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(
        harnessKey.currentState!.draft.overrideFor(day8)?.startTime,
        '09:00',
      );
      expect(find.text('próprio'), findsOneWidget);
    });
  });

  group('mudança de faixa — dias entram e saem', () {
    // A faixa do evento muda embaixo do editor: o operador estica ou encolhe a
    // data final enquanto a programação por dia está na tela. O risco aqui é
    // silencioso — um controller reaproveitado mostrando horário velho, ou um
    // ajuste apagado por um dia que apenas saiu de vista.
    testWidgets('encolher a faixa esconde a linha e PRESERVA o ajuste', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day9, '07:00'),
      );

      expect(fieldOf('quote_event_day_row_${_key(day9)}'), findsOneWidget);
      expect(textOf(tester, 'quote_event_day_start_${_key(day9)}'), '07:00');

      // A data final recuou para o dia 8.
      await repumpWithDays(tester, [day7, day8]);

      expect(fieldOf('quote_event_day_row_${_key(day9)}'), findsNothing);
      expect(
        harnessKey.currentState!.draft.overrideFor(day9)?.startTime,
        '07:00',
        reason:
            'o dia saiu da faixa, mas o ajuste não pode ser destruído — é o '
            'mesmo motivo pelo qual encolher e reexpandir é reversível',
      );
    });

    testWidgets('o dia ajustado volta com o horário PRÓPRIO, não com o padrão', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day9, '07:00'),
        defaultStart: '09:00',
      );

      // Sai da faixa, o padrão global muda, e o dia volta.
      await repumpWithDays(tester, [day7, day8], defaultStart: '08:00');
      await repumpWithDays(tester, threeDays, defaultStart: '08:00');

      expect(
        textOf(tester, 'quote_event_day_start_${_key(day9)}'),
        '07:00',
        reason:
            'o ajuste do dia vence o padrão novo, mesmo tendo ficado fora da '
            'tela enquanto o padrão mudou',
      );
      expect(find.text('próprio'), findsOneWidget);
      expect(
        textOf(tester, 'quote_event_day_start_${_key(day7)}'),
        '08:00',
        reason: 'os dias sem ajuste acompanham o padrão vigente',
      );
    });

    testWidgets('o dia SEM ajuste volta já com o padrão NOVO (sem texto velho)', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ),
        defaultStart: '09:00',
      );

      // O dia 9 existe na tela herdando 09:00, sai da faixa...
      expect(textOf(tester, 'quote_event_day_start_${_key(day9)}'), '09:00');
      await repumpWithDays(tester, [day7, day8], defaultStart: '08:00');

      // ...o padrão muda, e ele volta a ser exibido.
      await repumpWithDays(tester, threeDays, defaultStart: '08:00');

      expect(
        textOf(tester, 'quote_event_day_start_${_key(day9)}'),
        '08:00',
        reason:
            'os campos são sincronizados com o valor EFETIVO do dia a cada '
            'reconstrução; um controller reaproveitado não pode fixar o texto '
            'antigo',
      );
      expect(find.text('próprio'), findsNothing);
      expect(find.text('padrão'), findsNWidgets(3));
    });

    testWidgets('encolher para um dia só esconde o editor inteiro', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00'),
      );

      await repumpWithDays(tester, [day7]);

      expect(
        fieldOf('quote_event_day_times_mode'),
        findsNothing,
        reason:
            'com um dia só não há escolha: por dia e contínuo coincidem, e o '
            'próprio modelo normaliza para o legado ao gravar',
      );
      expect(
        harnessKey.currentState!.draft.overrideFor(day8)?.startTime,
        '10:00',
        reason: 'e o ajuste continua guardado, pronto para uma faixa nova',
      );
    });
  });

  group('modo revisão — controles travados', () {
    testWidgets('o seletor não responde e os campos ficam desabilitados', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00'),
        enabled: false,
      );

      await tester.tap(find.text(QuoteEventDayTimesEditor.perDayLabel));
      await tester.pumpAndSettle();
      expect(
        harnessKey.currentState!.draft.choice,
        QuoteEventDayTimesChoice.perDay,
        reason: 'nenhuma escolha nova pode entrar por um controle travado',
      );

      expect(enabledOf(tester, 'quote_event_day_start_${_key(day7)}'), isFalse);
      expect(enabledOf(tester, 'quote_event_day_end_${_key(day7)}'), isFalse);
      expect(
        fieldOf('quote_event_day_clear_start_${_key(day8)}'),
        findsNothing,
        reason: 'nem a limpeza de um ajuste fica disponível',
      );
    });

    testWidgets('a lista de dias continua VISÍVEL, só não editável', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        days: threeDays,
        draft: const QuoteEventDayTimesDraft(
          choice: QuoteEventDayTimesChoice.perDay,
        ).setStartTime(day8, '10:00'),
        enabled: false,
      );

      expect(
        fieldOf('quote_event_day_row_${_key(day8)}'),
        findsOneWidget,
        reason:
            'em revisão o operador precisa VER a programação para conferir o '
            'que está corrigindo',
      );
      expect(textOf(tester, 'quote_event_day_start_${_key(day8)}'), '10:00');
    });
  });
}

String _key(DateTime day) {
  final month = day.month.toString().padLeft(2, '0');
  final dayNumber = day.day.toString().padLeft(2, '0');
  return '${day.year}-$month-$dayNumber';
}

/// Hospeda o editor mantendo o rascunho — como a tela do orçamento.
class _EditorHarness extends StatefulWidget {
  const _EditorHarness({
    super.key,
    required this.days,
    required this.initialDraft,
    required this.defaultStartText,
    required this.defaultEndText,
    required this.enabled,
  });

  final List<DateTime> days;
  final QuoteEventDayTimesDraft initialDraft;
  final String defaultStartText;
  final String defaultEndText;
  final bool enabled;

  @override
  State<_EditorHarness> createState() => _EditorHarnessState();
}

class _EditorHarnessState extends State<_EditorHarness> {
  late QuoteEventDayTimesDraft draft = widget.initialDraft;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: QuoteEventDayTimesEditor(
            days: widget.days,
            draft: draft,
            defaultStartText: widget.defaultStartText,
            defaultEndText: widget.defaultEndText,
            enabled: widget.enabled,
            onDraftChanged: (next) {
              setState(() {
                draft = next;
              });
            },
          ),
        ),
      ),
    );
  }
}
