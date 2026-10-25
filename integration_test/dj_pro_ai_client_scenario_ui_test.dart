// HOMOLOGAÇÃO DE INTERFACE — cenário E (cadastro de cliente) pela UI REAL.
//
// Arquivo próprio de propósito: o cadastro de cliente é validado em um
// processo novo, sem herdar estado de conversa dos cenários de orçamento —
// exatamente como um usuário que abre o app e cadastra um cliente.
//
// Mesmo caminho do dono: navegação → conversa → digitação → envio → confirmação.
// Modelo de produção e banco real do container de homologação
// (`com.example.eventpro.homolog113`). Nenhum mock, nenhuma chamada direta.
//
//   flutter test integration_test/dj_pro_ai_client_scenario_ui_test.dart \
//     -d macos --dart-define-from-file=env.beta.json
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/clients/data/repositories/drift_client_repository.dart';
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

  testWidgets('E — cadastro de cliente pela conversa e no módulo Clientes',
      (tester) async {
    await _openPlay(tester);

    final database = AppDatabase.open();
    final clients = DriftClientRepository(database);
    final before = (await clients.listAll()).length;

    // Nome único por execução: garante criação real (não "já existe") sem
    // duplicar cadastros entre execuções da mesma homologação.
    final clientName =
        'Teste Interface 113 ${DateTime.now().millisecondsSinceEpoch % 100000}';

    await _send(
      tester,
      'Cadastre o cliente $clientName, telefone (67) 99999-0000.',
    );
    expect(_hasText('Confirma?'), isTrue);
    expect((await clients.listAll()).length, before);

    await _send(tester, 'Sim, pode cadastrar.');

    final after = await clients.listAll();
    expect(after.length, before + 1);
    final created = after.last;
    expect(created.name, clientName);
    // ignore: avoid_print
    print('EVIDÊNCIA E — ${created.name} / ${created.phone}');

    // Módulo Clientes, pela navegação real.
    await tester.tap(find.text('Clientes').last);
    await _pumpUntil(
      tester,
      () => _hasText(clientName),
      budget: const Duration(seconds: 30),
      because: 'o cliente aparecer na lista de Clientes',
    );
    // ignore: avoid_print
    print('EVIDÊNCIA E — cliente visível no módulo Clientes');
    await database.close();
  }, timeout: const Timeout(Duration(minutes: 10)));
}
