import 'dart:io';

import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:eventpro/features/dashboard/widgets/dashboard_mobile_overview.dart';
import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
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

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'));
  await inter.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('MEDIR logo e modulos', (tester) async {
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

    final logo = find.byKey(const Key('eventpro_brand_logo_dashboard'));
    final rect = tester.getRect(logo);
    stdout.writeln(
      'MED logo w=${rect.width.toStringAsFixed(1)} '
      'h=${rect.height.toStringAsFixed(1)} top=${rect.top.toStringAsFixed(1)}',
    );

    final modulos = find.text('MÓDULOS');
    stdout.writeln(
      'MED modulos h=${tester.getSize(modulos).height.toStringAsFixed(1)} '
      'w=${tester.getSize(modulos).width.toStringAsFixed(1)}',
    );

    final greeting = find.text('Marcelo.');
    stdout.writeln('MED saudacao ${tester.getSize(greeting)}');

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_check/logo_novo_430.png'),
    );
  });
}
