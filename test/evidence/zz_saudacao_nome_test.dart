import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:eventpro/features/dashboard/widgets/dashboard_mobile_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoWeather implements AgendaWeatherPort {
  const _NoWeather();

  @override
  Future<AgendaWeatherResult> read() async =>
      const AgendaWeatherResult.unavailable(AgendaWeatherFailure.noLocation);
}

Future<void> _pump(
  WidgetTester tester, {
  required String? greetingName,
  required String companyLine,
}) async {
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
            companyLine: companyLine,
            greetingName: greetingName,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('saudacao usa o nome real, nunca o rotulo de exemplo', (
    tester,
  ) async {
    await _pump(
      tester,
      greetingName: 'Representante',
      companyLine: 'Marcelo PP Festas & Eventos',
    );
    expect(find.text('Marcelo.'), findsOneWidget);
    expect(find.text('Representante.'), findsNothing);
    debugPrint('SAUDACAO caso 1 = Marcelo.');
  });

  testWidgets('saudacao usa o representante quando é nome de gente', (
    tester,
  ) async {
    await _pump(
      tester,
      greetingName: 'Marcelo',
      companyLine: 'Marcelo PP Festas & Eventos',
    );
    expect(find.text('Marcelo.'), findsOneWidget);
  });

  testWidgets('sem nome real, a saudacao fica sem nome', (tester) async {
    await _pump(
      tester,
      greetingName: 'Representante',
      companyLine: 'Empresa Demonstração',
    );
    expect(find.text('Representante.'), findsNothing);
    expect(find.text('Empresa.'), findsNothing);
  });
}
