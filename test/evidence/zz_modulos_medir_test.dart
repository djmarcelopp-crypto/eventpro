import 'dart:io';

import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:eventpro/features/dashboard/widgets/dashboard_mobile_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoWeather implements AgendaWeatherPort {
  const _NoWeather();

  @override
  Future<AgendaWeatherResult> read() async =>
      const AgendaWeatherResult.unavailable(AgendaWeatherFailure.noLocation);
}

void main() {
  testWidgets('MEDIR textos dos modulos', (tester) async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'));
    await inter.load();
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final snapshot = DashboardOperationsSnapshot.empty;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardOperationsProvider.overrideWith(
            (ref) => AsyncValue.data(snapshot),
          ),
          agendaWeatherPortProvider.overrideWithValue(const _NoWeather()),
        ],
        child: MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: DashboardMobileOverview(
              snapshot: snapshot,
              companyLine: 'MARCELO PP FESTAS & EVENTOS',
              greetingName: 'Marcelo',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final word in const [
      'compromissos',
      'Assinaturas',
      'despesas',
      'valores',
      'serviços',
      'contatos',
    ]) {
      final finder = find.textContaining(word);
      if (finder.evaluate().isEmpty) {
        stdout.writeln('MED "$word" = AUSENTE');
        continue;
      }
      final text = tester.widget<Text>(finder.first);
      final size = tester.getSize(finder.first);
      final r = tester.getRect(finder.first);
      stdout.writeln(
        'MED "$word" size=${text.style?.fontSize} '
        'box=${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)} '
        'top=${r.top.toStringAsFixed(1)} bottom=${r.bottom.toStringAsFixed(1)}',
      );
    }

    // Limite do cartão e da área de texto.
    final card = find.byKey(const Key('dashboard_mobile_modules'));
    stdout.writeln('MED grid h=${tester.getSize(card).height.toStringAsFixed(1)}');

    // Saudações.
    for (final line in ['Boa noite,', 'Marcelo.', 'Bom dia,', 'Boa tarde,']) {
      if (find.text(line).evaluate().isNotEmpty) {
        stdout.writeln('MED saudacao ok: $line');
      }
    }
  });
}
