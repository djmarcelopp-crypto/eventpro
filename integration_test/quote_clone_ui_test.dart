// VALIDAÇÃO DE HOMOLOGAÇÃO — ORC-2026-0013 reparado na interface real.
//
// Somente leitura: abre o app, navega para Orçamentos, confere o cartão e o
// detalhe. Não cria, edita nem apaga nada.
//
// O Runner precisa ser compilado com o bundle id do container que tem os dados
// (`com.example.eventpro.pro112`), nunca com o identificador oficial:
//
//   flutter test integration_test/quote_clone_ui_test.dart \
//     -d macos --dart-define-from-file=env.beta.json
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _quoteId = 'asst-quote-39d07ec5d0315c29';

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

  testWidgets('ORC-2026-0013 mostra os valores restaurados', (tester) async {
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

    await _pumpUntil(
      tester,
      () => find.text('Orçamentos').evaluate().isNotEmpty,
      because: 'a navegação do app',
    );
    await tester.tap(find.text('Orçamentos').last);
    await _pumpUntil(
      tester,
      () => find.text('ORC-2026-0013').evaluate().isNotEmpty,
      because: 'o orçamento na lista',
    );

    expect(_hasText('Mayara e Marcos'), isTrue,
        reason: 'cliente do snapshot precisa aparecer na lista');
    expect(_hasText('8 itens'), isTrue,
        reason: 'a lista precisa refletir os 8 itens');
    expect(_hasText('R\$ 6.000,00'), isTrue,
        reason: 'o total restaurado precisa aparecer na lista');
    // ignore: avoid_print
    print('EVIDÊNCIA UI — lista: ORC-2026-0013 | Mayara e Marcos | '
        '8 itens | R\$ 6.000,00');

    await tester.tap(find.byKey(const Key('quote_list_item_tap_$_quoteId')));
    await _pumpUntil(
      tester,
      () => _hasText('RIDER BANDA SIMPLIFICADO'),
      because: 'o detalhe com os itens restaurados',
    );

    final detail = _allText().toLowerCase();
    expect(detail.contains('itens do orçamento (8)'), isTrue,
        reason: 'o cabeçalho precisa contar os 8 itens');
    final showAll = find.byKey(const Key('quote_items_show_all_button'));
    if (showAll.evaluate().isNotEmpty) {
      await tester.ensureVisible(showAll);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(showAll);
      await tester.pump(const Duration(milliseconds: 400));
    }

    final expanded = _allText().toLowerCase();
    for (final expected in [
      'ORC-2026-0013',
      'Mayara e Marcos',
      'Casamento Mayara e Marcos',
      'DJ',
      'KIT ILUMINAÇÃO CÊNICA',
      'PRATICÁVEL',
      'RIDER BANDA SIMPLIFICADO',
      'MOVING HEAD 9R',
      'R\$ 8.800,00',
      'R\$ 2.800,00',
      'R\$ 6.000,00',
    ]) {
      expect(expanded.contains(expected.toLowerCase()), isTrue,
          reason: 'o detalhe precisa conter "$expected"');
    }
    // ignore: avoid_print
    print('EVIDÊNCIA UI — detalhe: cliente, evento, 8 itens, subtotal '
        'R\$ 8.800,00, desconto R\$ 2.800,00, total R\$ 6.000,00');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
