import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agenda_test_helpers.dart';

/// REGRESSÃO — ESCALA VERTICAL DA RÉGUA (Agenda mobile).
///
/// A grade desenha a régua de hora a hora (`hourHeight`) e posiciona cada
/// compromisso pelo horário REAL. Quando os dois lados usavam escalas
/// diferentes, todo bloco caía abaixo do seu horário: 10:30–11:30 aparecia
/// começando perto das 11:00 e esticado por mais de uma hora.
///
/// Aqui a expectativa é medida contra a PRÓPRIA régua desenhada (centro dos
/// rótulos “10:00”/“11:00”), e não contra um número fixo — assim o teste
/// continua válido se a altura de hora mudar.
final _today = DateTime(2026, 10, 29);

AgendaBlock _event({
  required String id,
  required String title,
  required int startHour,
  int startMinute = 0,
  required int endHour,
  int endMinute = 0,
}) {
  final start = DateTime(
    _today.year,
    _today.month,
    _today.day,
    startHour,
    startMinute,
  );
  final end = DateTime(_today.year, _today.month, _today.day, endHour, endMinute);
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: end,
    createdAt: start,
    updatedAt: start,
    scope: AgendaOccupancyScope.commercial,
    kind: AgendaBlockKind.event,
  );
}

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await inter.load();
  final serif = FontLoader('Playfair Display')
    ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
  await serif.load();
  final roboto = FontLoader('Roboto')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await roboto.load();
}

void main() {
  setUpAll(_fonts);

  testWidgets('10:30–11:30 e 14:00–15:00 ocupam exatamente a régua', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    await pumpAgendaApp(
      tester,
      today: _today,
      settleAfterPump: false,
      blocks: [
        _event(
          id: 'isabella',
          title: 'Apresentação Isabella',
          startHour: 10,
          startMinute: 30,
          endHour: 11,
          endMinute: 30,
        ),
        _event(
          id: 'zebu',
          title: 'Recolher Som Zebu Leilões',
          startHour: 14,
          endHour: 15,
        ),
      ],
    );
    // Frames manuais: o cartão de clima mantém um indicador ativo e
    // `pumpAndSettle` não é um sinal confiável neste módulo.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    double hourLine(String label) {
      final finder = find.text(label);
      expect(finder, findsWidgets, reason: 'o rótulo $label existe na régua');
      final rect = tester.getRect(finder.first);
      return rect.center.dy;
    }

    final hourHeight = hourLine('11:00') - hourLine('10:00');

    final isabella = tester.getRect(
      find.byKey(const Key('agenda_mobile_grid_event_block-isabella')),
    );
    final zebu = tester.getRect(
      find.byKey(const Key('agenda_mobile_grid_event_block-zebu')),
    );

    // O bloco de 10:30 começa MEIA HORA depois do fio das 10:00 — nem acima,
    // nem abaixo — e termina no fio das 11:30.
    expect(isabella.top, closeTo(hourLine('10:00') + hourHeight / 2, 1.5));
    expect(isabella.bottom, closeTo(hourLine('11:00') + hourHeight / 2, 1.5));
    expect(isabella.height, closeTo(hourHeight, 1.5));

    // Um compromisso de hora cheia encosta o topo no próprio fio.
    expect(zebu.top, closeTo(hourLine('14:00'), 1.5));
    expect(zebu.bottom, closeTo(hourLine('15:00'), 1.5));
    expect(zebu.height, closeTo(hourHeight, 1.5));

    expect(tester.takeException(), isNull);
  });
}
