import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:eventpro/features/dashboard/widgets/dashboard_mobile_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// ACABAMENTO FINO — ÍCONE DE CLIENTES na Home mobile.
///
/// A referência oficial representa Clientes com **mais de uma pessoa**
/// (dois contatos). A Home do iPhone havia regredido para um avatar único; o
/// glifo de grupo é o aprovado e não pode voltar atrás.
class _NoWeather implements AgendaWeatherPort {
  const _NoWeather();

  @override
  Future<AgendaWeatherResult> read() async =>
      const AgendaWeatherResult.unavailable(AgendaWeatherFailure.noLocation);
}

Future<void> _pump(WidgetTester tester) async {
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
            companyLine: 'Marcelo PP Festas & Eventos',
            greetingName: 'Marcelo',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Clientes mostra mais de uma pessoa', (tester) async {
    await _pump(tester);

    expect(
      find.byIcon(Icons.people_outline),
      findsOneWidget,
      reason: 'o cartão de Clientes precisa do glifo de grupo da referência',
    );
    expect(
      find.byIcon(Icons.person_outline_rounded),
      findsNothing,
      reason: 'avatar único é a regressão apontada no iPhone',
    );
  });

  testWidgets('os outros cinco módulos mantêm os ícones aprovados', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);
    expect(find.byIcon(Icons.description_outlined), findsOneWidget);
    expect(find.byIcon(Icons.draw_outlined), findsOneWidget);
    expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
    expect(find.byIcon(Icons.account_balance_wallet_outlined), findsOneWidget);
  });
}
