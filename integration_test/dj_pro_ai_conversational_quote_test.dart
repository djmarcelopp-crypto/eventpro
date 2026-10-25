// HOMOLOGAÇÃO DE INTERFACE — o fluxo conversacional do DJ PRO AI dirigido pela
// UI REAL do app (mesmos widgets, mesmos providers, mesmo Drift, mesmo modelo).
//
// Não há atalho: o teste toca "DJ PRO AI" na navegação, digita no compositor da
// conversa, toca em "Enviar", lê a resposta renderizada e confirma na conversa.
// O modelo é o de produção (`--dart-define-from-file=env.beta.json`) e o banco é
// o real do container do app usado no build — por isso o Runner é compilado com
// o bundle id de homologação (`com.example.eventpro.homolog113`), nunca com o
// identificador oficial.
//
//   flutter test integration_test/dj_pro_ai_conversational_quote_test.dart \
//     -d macos --dart-define-from-file=env.beta.json
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const Duration _modelBudget = Duration(seconds: 120);

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration budget = _modelBudget,
  String? because,
}) async {
  final end = DateTime.now().add(budget);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (condition()) return;
  }
  fail('tempo esgotado esperando ${because ?? 'a condição'}');
}

bool _hasText(String text) {
  final widgets = WidgetsBinding.instance.rootElement;
  if (widgets == null) return false;
  var found = false;
  void visit(Element element) {
    if (found) return;
    final widget = element.widget;
    if (widget is Text && (widget.data ?? '').contains(text)) {
      found = true;
      return;
    }
    element.visitChildren(visit);
  }

  visit(widgets);
  return found;
}

Finder _composer() => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      widget.decoration?.hintText == 'Pergunte qualquer coisa',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cria orçamento pela conversa real na interface', (tester) async {
    // Janela de desktop com espaço para a navegação e a conversa.
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: EventProApp()));
    await tester.pump(const Duration(seconds: 2));

    // Splash → Entrar.
    if (_hasText('Entrar')) {
      await tester.tap(find.text('Entrar').last);
      await tester.pump(const Duration(seconds: 1));
    }

    // Navegação normal da interface: o item "DJ PRO AI" da barra do app.
    await _pumpUntil(
      tester,
      () => find.text('DJ PRO AI').evaluate().isNotEmpty,
      because: 'a navegação do app',
    );
    await tester.tap(find.text('DJ PRO AI').last);
    await _pumpUntil(
      tester,
      () => _composer().evaluate().isNotEmpty,
      because: 'o compositor da conversa',
    );

    final quotesBefore = await DriftQuoteRepository(
      AppDatabase.open(),
    ).listAll();
    // ignore: avoid_print
    print('EVIDÊNCIA — orçamentos antes: ${quotesBefore.length}');

    // PEDIDO — exatamente o caso da missão.
    await tester.enterText(
      _composer().first,
      'Faça um orçamento de um palco de praticável de 3 x 6 metros '
      'por R\$ 2.000.',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Enviar').last);

    // O modelo consulta o catálogo e devolve a proposta com a conta itemizada.
    await _pumpUntil(
      tester,
      () => _hasText('Confirma?'),
      because: 'a proposta com pedido de confirmação',
    );
    // ignore: avoid_print
    print('EVIDÊNCIA — proposta renderizada na conversa (Confirma? presente)');

    // CONFIRMAÇÃO — pela conversa, como o dono faria.
    await tester.enterText(_composer().first, 'Sim, pode criar.');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Enviar').last);

    await _pumpUntil(
      tester,
      () => _hasText('Orçamento criado'),
      budget: const Duration(seconds: 60),
      because: 'a confirmação da gravação',
    );

    // LEITURA DE VOLTA — no banco real do app, pelo repositório de produção.
    final database = AppDatabase.open();
    final quotesAfter = await DriftQuoteRepository(database).listAll();
    // ignore: avoid_print
    print('EVIDÊNCIA — orçamentos depois: ${quotesAfter.length}');
    expect(
      quotesAfter.length,
      quotesBefore.length + 1,
      reason: 'o rascunho criado pela conversa precisa existir no banco',
    );

    final created = quotesAfter.last;
    // ignore: avoid_print
    print(
      'EVIDÊNCIA — ${created.number} cliente="${created.clientSnapshot.displayName}" '
      'itens=${created.items.length} '
      '${created.items.map((i) => '${i.name} ${i.quantity}×${i.unitPriceCents}').join(', ')} '
      'subtotal=${created.subtotalCents} total=${created.totalCents}',
    );
    expect(created.items, isNotEmpty);
    expect(created.totalCents, greaterThan(0));

    await database.close();
  }, timeout: const Timeout(Duration(minutes: 6)));
}
