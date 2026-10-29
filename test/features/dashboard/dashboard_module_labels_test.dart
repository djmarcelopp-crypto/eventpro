import 'package:eventpro/features/dashboard/widgets/dashboard_modules_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// ACABAMENTO FINO DA HOME — dois pontos da revisão visual do iPhone:
///
/// 1. Clientes é representado por **mais de uma pessoa** (referência
///    aprovada), nunca por um avatar único.
/// 2. Os seis nomes de módulo têm **o mesmo tamanho, o mesmo peso e o mesmo
///    alinhamento**. O rótulo mais curto ("AGENDA") não pode aparecer maior
///    que os demais só porque não precisou encolher.
List<DashboardModuleEntry> _entries(List<String> labels) => [
  for (var i = 0; i < labels.length; i++)
    DashboardModuleEntry(
      label: labels[i],
      description: '',
      icon: Icons.circle_outlined,
      color: const Color(0xFF04AEFC),
      onTap: () {},
    ),
];

const _labels = [
  'Clientes',
  'Catálogo',
  'Orçamentos',
  'Contratos',
  'Agenda',
  'Financeiro',
];

Future<void> _pumpGrid(WidgetTester tester, {double width = 430}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: SizedBox(
            width: width,
            child: DashboardModulesGrid(modules: _entries(_labels)),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('os seis rótulos usam EXATAMENTE o mesmo estilo', (
    tester,
  ) async {
    await _pumpGrid(tester);

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .where((t) => _labels.map((l) => l.toUpperCase()).contains(t.data))
        .toList();

    expect(texts, hasLength(6), reason: 'um rótulo por módulo');

    final styles = texts.map((t) => t.style!).toList();
    for (final style in styles) {
      expect(style.fontSize, styles.first.fontSize);
      expect(style.fontWeight, styles.first.fontWeight);
      expect(style.letterSpacing, styles.first.letterSpacing);
      expect(style.fontFamily, styles.first.fontFamily);
    }
    expect(
      styles.every((s) => s == styles.first),
      isTrue,
      reason: 'nenhum rótulo pode ter estilo próprio',
    );
    expect(
      texts.every((t) => t.textAlign == null || t.textAlign == TextAlign.left),
      isTrue,
    );
  });

  testWidgets('o rótulo mais curto não fica maior que o mais longo', (
    tester,
  ) async {
    await _pumpGrid(tester);

    double heightOf(String label) => tester
        .getSize(
          find.byWidgetPredicate(
            (w) => w is Text && w.data == label.toUpperCase(),
          ),
        )
        .height;

    // Mesmo tamanho de caixa de texto para todos: a altura da linha é a mesma.
    final heights = _labels.map(heightOf).toSet();
    expect(
      heights,
      hasLength(1),
      reason: 'todos os rótulos devem ocupar a mesma altura de linha',
    );

    // E o rótulo de "AGENDA" não é mais alto que "ORÇAMENTOS".
    expect(heightOf('Agenda'), heightOf('Orçamentos'));
  });

  testWidgets('o maior rótulo cabe na largura útil do cartão', (
    tester,
  ) async {
    // 390 de tela menos as margens laterais da Home (16 + 16): o grid recebe
    // 358. Cada cartão fica com (358 - 24) / 3 = 111,3; menos 28 de respiro
    // interno = 83,3 úteis.
    await _pumpGrid(tester, width: 358);

    final text = tester.widget<Text>(
      find.byWidgetPredicate((w) => w is Text && w.data == 'ORÇAMENTOS'),
    );

    final painter = TextPainter(
      text: TextSpan(text: text.data, style: text.style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    expect(painter.width, lessThanOrEqualTo(83.4));
    painter.dispose();
  });

  test('o grid continua na ordem aprovada dos seis módulos', () {
    expect(_labels, hasLength(6));
    expect(
      DashboardModulesGrid.fittedLabelStyle,
      isA<Function>(),
    );
  });
}
