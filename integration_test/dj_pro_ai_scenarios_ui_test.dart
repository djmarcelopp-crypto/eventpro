// HOMOLOGAÇÃO DE INTERFACE — cenários B, C, D e E pela UI REAL do DJ PRO AI.
//
// Mesmo caminho do dono: navegação → conversa → digitação → envio → confirmação.
// Modelo de produção e banco real do container de homologação
// (`com.example.eventpro.homolog113`). Nenhum mock, nenhuma chamada direta.
//
//   flutter test integration_test/dj_pro_ai_scenarios_ui_test.dart \
//     -d macos --dart-define-from-file=env.beta.json
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const Duration _modelBudget = Duration(seconds: 120);

Finder _composer() => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      widget.decoration?.hintText == 'Pergunte qualquer coisa',
);

bool _composerEnabled() {
  final field = _composer();
  if (field.evaluate().isEmpty) return false;
  return (field.evaluate().first.widget as TextField).enabled ?? true;
}

int _countText(String needle) {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return 0;
  final target = needle.toLowerCase();
  var count = 0;
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Text && (widget.data ?? '').toLowerCase().contains(target)) {
      count++;
    }
    element.visitChildren(visit);
  }

  visit(root);
  return count;
}

bool _hasText(String needle) => _countText(needle) > 0;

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

/// Abre o app pelo caminho normal e entra na conversa do DJ PRO AI.
Future<void> _openPlay(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  // Garante árvore realmente nova entre cenários: `pumpWidget` com o mesmo
  // widget reaproveita o estado anterior (controllers podem ficar com resíduo
  // do turno do cenário anterior). Descartar a árvore antes reproduz o app
  // aberto do zero, como o usuário faria.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpWidget(const ProviderScope(child: EventProApp()));
  await tester.pump(const Duration(seconds: 2));
  if (_hasText('Entrar')) {
    await tester.tap(find.text('Entrar').last);
    await tester.pump(const Duration(seconds: 1));
  }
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
}

/// Digita e envia pela interface; espera o turno inteiro terminar.
///
/// O que conta como "envio aceito" é o compositor ficar ocupado (o turno
/// começar). Texto limpo sem turno significa toque perdido — caso em que a
/// digitação é repetida, exatamente como o usuário faria. Isso é robustez de
/// harness, não afrouxamento: sem turno iniciado o teste falha.
Future<void> _send(WidgetTester tester, String text) async {
  final sendTargets = <Finder>[
    find.byTooltip('Enviar'),
    find.byIcon(Icons.send),
  ];

  var started = false;
  for (var attempt = 0; attempt < 3 && !started; attempt++) {
    await _pumpUntil(
      tester,
      _composerEnabled,
      budget: const Duration(seconds: 15),
      because: 'o compositor ficar livre',
    );

    // Digitar em um campo que acabou de receber foco pode não aplicar na
    // primeira tentativa em builds de integração; repetir é o que o usuário
    // faria.
    var typed = '';
    for (var typing = 0; typing < 3 && typed.trim().isEmpty; typing++) {
      await tester.tap(_composer().first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(_composer().first, text);
      await tester.pump(const Duration(milliseconds: 500));
      final field = _composer().evaluate().first.widget as TextField;
      typed = field.controller?.text ?? '';
    }
    if (typed.trim().isEmpty) fail('o texto não entrou no compositor');

    for (final target in sendTargets) {
      if (target.evaluate().isEmpty) continue;
      await tester.tap(target.last);
      await tester.pump(const Duration(milliseconds: 400));
      if (!_composerEnabled()) {
        started = true;
        break;
      }
    }
  }
  if (!started) fail('o envio não começou');

  await _pumpUntil(
    tester,
    () => _composerEnabled() == true,
    because: 'a resposta do turno terminar',
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('C — preço de item do catálogo pela conversa', (tester) async {
    await _openPlay(tester);

    final database = AppDatabase.open();
    final quotes = DriftQuoteRepository(database);
    final before = (await quotes.listAll()).length;

    await _send(tester, 'Quanto custa o MOVING HEAD 9R?');
    expect(
      _hasText('100'),
      isTrue,
      reason: 'a resposta precisa trazer o preço do catálogo (R\$ 100,00)',
    );
    expect((await quotes.listAll()).length, before);
    // ignore: avoid_print
    print('EVIDÊNCIA C — preço do catálogo respondido na conversa');
    await database.close();
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('B — dados faltantes não gravam nada', (tester) async {
    await _openPlay(tester);

    final database = AppDatabase.open();
    final quotes = DriftQuoteRepository(database);
    final before = (await quotes.listAll()).length;

    await _send(tester, 'Faça um orçamento para um aniversário.');
    expect(
      _hasText('cliente'),
      isTrue,
      reason: 'o agente precisa pedir os dados que faltam',
    );
    expect(
      (await quotes.listAll()).length,
      before,
      reason: 'dados faltantes nunca podem virar rascunho',
    );
    // ignore: avoid_print
    print('EVIDÊNCIA B — perguntou o que falta e não gravou');
    await database.close();
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('D — orçamento com vários itens: proposta, confirmação e '
      'persistência', (tester) async {
    await _openPlay(tester);

    final database = AppDatabase.open();
    final quotes = DriftQuoteRepository(database);
    final before = (await quotes.listAll()).length;

    await _send(
      tester,
      'Monte um orçamento para o cliente Kayque Jhonatan Oliveria Dutra '
      'com 2 MOVING HEAD 9R e 4 PAR LED 15X15 RGBWA para um evento em '
      '20/12/2026.',
    );
    expect(
      _hasText('Confirma?'),
      isTrue,
      reason: 'a proposta precisa ser apresentada antes de gravar',
    );
    expect((await quotes.listAll()).length, before, reason: 'nada sem confirmar');

    await _send(tester, 'Sim, pode criar.');

    final after = await quotes.listAll();
    expect(after.length, before + 1, reason: 'o rascunho precisa ser criado');
    final created = after.last;
    // ignore: avoid_print
    print(
      'EVIDÊNCIA D — ${created.number} itens='
      '${created.items.map((i) => '${i.name} ${i.quantity}×${i.unitPriceCents}').join(', ')} '
      'subtotal=${created.subtotalCents} total=${created.totalCents}',
    );
    expect(created.items, hasLength(2));
    expect(created.totalCents, greaterThan(0));
    await database.close();
  }, timeout: const Timeout(Duration(minutes: 10)));
}
