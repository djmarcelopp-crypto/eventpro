// VALIDAÇÃO DE RECUPERAÇÃO — ORC-2026-0014 na interface real da build 112.
//
// Somente leitura: abre o app, navega para Orçamentos, confere o cartão e o
// detalhe. Não cria, edita nem apaga nada. Usa o banco real do container
// `com.example.eventpro.pro112` (por isso o Runner é compilado com esse bundle
// id — nunca com o identificador oficial).
//
//   flutter test integration_test/quote_recovery_ui_test.dart \
//     -d macos --dart-define-from-file=env.beta.json
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _quoteId = 'asst-quote-c285ae4069cac0d4';

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration budget = const Duration(seconds: 30),
  String? because,
}) async {
  final end = DateTime.now().add(budget);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (condition()) return;
  }
  fail('tempo esgotado esperando ${because ?? 'a condição'}');
}

String _allText() {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return '';
  final buffer = StringBuffer();
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Text) {
      buffer.writeln(widget.data ?? '');
    }
    element.visitChildren(visit);
  }

  visit(root);
  return buffer.toString();
}

bool _hasText(String needle) => _allText().contains(needle);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ORC-2026-0014 aparece com os dados recuperados', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: EventProApp()));
    await tester.pump(const Duration(seconds: 2));
    if (_hasText('Entrar')) {
      await tester.tap(find.text('Entrar').last);
      await tester.pump(const Duration(seconds: 1));
    }

    // Navegação real: barra do app -> Orçamentos.
    await _pumpUntil(
      tester,
      () => find.text('Orçamentos').evaluate().isNotEmpty,
      because: 'a navegação do app',
    );
    await tester.tap(find.text('Orçamentos').last);
    await _pumpUntil(
      tester,
      () => find.text('ORC-2026-0014').evaluate().isNotEmpty,
      because: 'o orçamento na lista',
    );

    // Cartão da lista: cliente, número, contagem de itens e total.
    expect(_hasText('Janete Machado Moreira'), isTrue,
        reason: 'cliente do snapshot precisa aparecer na lista');
    expect(_hasText('16 itens'), isTrue,
        reason: 'a lista precisa refletir os 16 itens');
    expect(_hasText('R\$ 6.000,00'), isTrue,
        reason: 'o total recuperado precisa aparecer na lista');
    // ignore: avoid_print
    print('EVIDÊNCIA UI — lista: ORC-2026-0014 | Janete Machado Moreira | '
        '16 itens | R\$ 6.000,00');

    // Detalhe do orçamento.
    await tester.tap(find.byKey(const Key('quote_list_item_tap_$_quoteId')));
    await _pumpUntil(
      tester,
      () => _hasText('MESA DM20 SOUNDKING'),
      because: 'o detalhe com os itens recuperados',
    );

    final detail = _allText().toLowerCase();
    // O detalhe recolhe a lista em 6 itens; expandir é o caminho normal do
    // usuário e prova que os 16 itens chegaram. Cabeçalhos são uppercase.
    expect(detail.contains('itens do orçamento (16)'), isTrue,
        reason: 'o cabeçalho precisa contar os 16 itens');
    final showAll = find.byKey(const Key('quote_items_show_all_button'));
    await tester.ensureVisible(showAll);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(showAll);
    await tester.pump(const Duration(milliseconds: 400));

    final expanded = _allText().toLowerCase();
    for (final expected in [
      'ORC-2026-0014',
      'Janete Machado Moreira',
      'Casamento Mayara & Marcos',
      'Casarão Eventos',
      'MESA DM20 SOUNDKING',
      'PRATICÁVEL',
      'MOVING HEAD 9R',
      'R\$ 9.130,00',
      'R\$ 3.130,00',
      'R\$ 6.000,00',
    ]) {
      expect(expanded.contains(expected.toLowerCase()), isTrue,
          reason: 'o detalhe precisa conter "$expected"');
    }
    // ignore: avoid_print
    print('EVIDÊNCIA UI — detalhe: cliente, evento, itens, subtotal '
        'R\$ 9.130,00, desconto R\$ 3.130,00, total R\$ 6.000,00');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
