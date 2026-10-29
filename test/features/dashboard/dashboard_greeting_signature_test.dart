import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:eventpro/features/dashboard/widgets/dashboard_mobile_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// ACABAMENTO FINO — ASSINATURA PESSOAL DA SAUDAÇÃO.
///
/// Decisão do PO: a fonte tecnológica da referência vale **somente no nome**
/// da saudação. "Bom dia," (ou "Boa tarde,"/"Boa noite,"), a data, o clima, os
/// módulos, os compromissos e a navegação continuam na fonte limpa (Inter).
///
/// O teste trava os dois lados do escopo: o nome PRECISA estar em Questrial e
/// TODO o resto PRECISA continuar em Inter — se alguém aplicar a família no
/// tema ou em outro widget, isto quebra.
const _signature = 'Questrial';
const _clean = 'Inter';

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

TextStyle _styleOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!;

void main() {
  testWidgets('o nome da saudação usa a assinatura tecnológica', (
    tester,
  ) async {
    await _pump(tester);

    final name = _styleOf(tester, 'Marcelo.');
    expect(name.fontFamily, _signature);
    expect(name.color, const Color(0xFFF1BF61));
  });

  testWidgets('"Bom dia," e a data continuam na fonte limpa', (tester) async {
    await _pump(tester);

    final greeting = tester
        .widgetList<Text>(find.byType(Text))
        .firstWhere((t) => (t.data ?? '').endsWith(','));
    expect(greeting.style!.fontFamily, _clean);

    // Data por extenso ("Quinta-feira, 29 de outubro") — nunca a assinatura.
    final date = tester
        .widgetList<Text>(find.byType(Text))
        .firstWhere((t) => (t.data ?? '').contains(' de '));
    expect(date.style!.fontFamily, _clean);
  });

  testWidgets('módulos, faixa e compromissos não herdam a assinatura', (
    tester,
  ) async {
    await _pump(tester);

    for (final label in [
      'MÓDULOS',
      'CLIENTES',
      'CATÁLOGO',
      'ORÇAMENTOS',
      'CONTRATOS',
      'AGENDA',
      'FINANCEIRO',
    ]) {
      final style = _styleOf(tester, label);
      expect(
        style.fontFamily,
        _clean,
        reason: 'o rótulo $label não pode usar a fonte do nome',
      );
    }
  });

  testWidgets('nenhum outro texto da Home usa a assinatura', (tester) async {
    await _pump(tester);

    final offenders = tester
        .widgetList<Text>(find.byType(Text))
        .where((t) => t.style?.fontFamily == _signature)
        .map((t) => t.data)
        .toList();

    expect(
      offenders,
      ['Marcelo.'],
      reason: 'a assinatura é exclusiva do nome na saudação',
    );
  });
}
