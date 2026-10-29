import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agenda_test_helpers.dart';

/// REGRESSÃO — ADAPTAÇÃO MOBILE/TABLET DA AGENDA.
///
/// Cobre o que a reforma mobile corrigiu, em viewports reais de aparelho:
///
///   • nenhum modo (Dia, Semana, Mês, Lista) pode estourar o layout;
///   • o cabeçalho da folha do dia (numeral + dia da semana + `‹ Hoje ›`) não
///     pode ser cortado nem empurrado para fora da folha;
///   • o seletor de escopo/fonte não pode sair da largura da tela;
///   • a navegação de dia continua acessível.
///
/// Os frames são avançados manualmente: a leitura do clima pode manter um
/// indicador de progresso ativo e `pumpAndSettle` não é um sinal confiável
/// neste módulo.
Future<void> _loadFonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await inter.load();
  final serif = FontLoader('Playfair Display')
    ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
  await serif.load();
  final vibes = FontLoader('Great Vibes')
    ..addFont(rootBundle.load('assets/fonts/GreatVibes-Regular.ttf'));
  await vibes.load();
  // Sem o mapeamento o Material cai na Ahem (retângulos) no harness de teste.
  final roboto = FontLoader('Roboto')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await roboto.load();
}

Future<void> _advance(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUpAll(_loadFonts);

  const viewports = <String, Size>{
    'iPhone 430x932': Size(430, 932),
    'Android 360x800': Size(360, 800),
    'iPad 834x1112': Size(834, 1112),
    'iPad paisagem 1112x834': Size(1112, 834),
  };

  const modes = <String>['Dia', 'Semana', 'Mês', 'Lista'];

  for (final viewport in viewports.entries) {
    group(viewport.key, () {
      for (final mode in modes) {
        testWidgets('modo $mode sem estouro de layout', (tester) async {
          tester.view.physicalSize = viewport.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await pumpAgendaApp(tester, settleAfterPump: false);
          await _advance(tester);
          expect(
            tester.takeException(),
            isNull,
            reason: 'o modo Dia não pode estourar em ${viewport.key}',
          );

          if (mode != 'Dia') {
            final tabs = find.text(mode);
            expect(tabs, findsWidgets, reason: 'a aba $mode existe');
            await tester.tap(tabs.first, warnIfMissed: false);
            await _advance(tester);
            expect(
              tester.takeException(),
              isNull,
              reason: 'o modo $mode não pode estourar em ${viewport.key}',
            );
          }

          // Nada pode ser desenhado fora da tela.
          final width = viewport.value.width;
          for (final key in const [
            'agenda_view_mode_toggle',
            'agenda_scope_controls',
          ]) {
            final finder = find.byKey(Key(key));
            if (finder.evaluate().isEmpty) continue;
            final rect = tester.getRect(finder);
            expect(rect.left, greaterThanOrEqualTo(-0.5));
            expect(
              rect.right,
              lessThanOrEqualTo(width + 0.5),
              reason: '$key não pode vazar a tela',
            );
          }
        });
      }

      testWidgets('folha do dia mantém a hierarquia da data', (tester) async {
        tester.view.physicalSize = viewport.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await pumpAgendaApp(tester, settleAfterPump: false);
        await _advance(tester);

        // A navegação de dia continua acessível e visível — em QUALQUER
        // composição (folha do dia na tela larga, grade 08:00–22:00 no
        // celular), as três chaves carregam o mesmo significado.
        for (final key in const [
          'agenda_previous_day_button',
          'agenda_today_button',
          'agenda_next_day_button',
        ]) {
          final finder = find.byKey(Key(key));
          expect(finder, findsOneWidget, reason: '$key deve existir');
          final rect = tester.getRect(finder);
          expect(rect.width, greaterThan(0));
          expect(rect.right, lessThanOrEqualTo(viewport.value.width + 0.5));
        }

        // Abaixo do breakpoint a Agenda usa a composição própria do celular
        // (referência 05): cabeçalho com o voltar à esquerda e o CTA dourado
        // “+ Novo evento” à direita, seletor Dia/Semana/Mês/Lista e a grade.
        // O título grande “Agenda” saiu do topo — a tela já é a Agenda. A folha
        // do dia é a composição da tela larga — não existe no celular.
        if (viewport.value.width < 700) {
          for (final key in const [
            'agenda_mobile_back',
            'agenda_mobile_new_event',
            'agenda_view_mode_toggle',
            'agenda_mobile_scroll',
          ]) {
            expect(
              find.byKey(Key(key)),
              findsWidgets,
              reason: '$key deve existir na composição mobile',
            );
          }
          // Voltar à esquerda, CTA à direita, ambos na MESMA linha de topo.
          final backRect = tester.getRect(
            find.byKey(const Key('agenda_mobile_back')).first,
          );
          final newRect = tester.getRect(
            find.byKey(const Key('agenda_mobile_new_event')).first,
          );
          final width = viewport.value.width;
          expect(backRect.left, lessThan(width / 3));
          expect(newRect.left, greaterThan(width / 2));
          expect(newRect.right, lessThanOrEqualTo(width + 0.5));
          expect(
            (newRect.center.dy - backRect.center.dy).abs(),
            lessThan(8),
            reason: 'voltar e “+ Novo evento” dividem a linha do topo',
          );
          return;
        }

        // O numeral do dia é o elemento de MAIOR hierarquia da folha — não pode
        // ser cortado nem sair da folha em nenhum viewport.
        final dayNumber = find.byKey(const Key('agenda_notebook_day_number'));
        expect(dayNumber, findsOneWidget);
        final numberRect = tester.getRect(dayNumber);
        final sheetRect = tester.getRect(
          find.byKey(const Key('agenda_day_details')),
        );
        expect(numberRect.left, greaterThanOrEqualTo(sheetRect.left - 0.5));
        expect(
          numberRect.right,
          lessThanOrEqualTo(sheetRect.right + 0.5),
          reason: 'o numeral do dia não pode vazar a folha',
        );
      });
    });
  }
}
