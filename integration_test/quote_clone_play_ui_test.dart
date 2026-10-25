// HOMOLOGAÇÃO 114 — clonagem e edição pela INTERFACE real.
//
// Roda o app de verdade (widgets + Riverpod + Drift) contra o container
// `com.example.eventpro.homolog114`, semeado com uma cópia do banco ativo.
// O bundle id do Runner é o de homologação: o banco oficial nunca é aberto.
//
// FASE A — clonar ORC-2026-0006 para um cliente novo (nome livre).
//   Prova: novo número, 8 itens, pacotes com composição, subtotal, desconto e
//   total idênticos à origem.
//
// FASE B — clonar para o MESMO cliente cadastrado e editar o clone.
//   Editar exige cliente resolvido (o clone de nome livre não tem cadastro),
//   então a prova de isolamento usa o cliente real. Depois de zerar o desconto
//   do clone, a origem precisa continuar em R$ 6.000,00 — lida do próprio
//   resumo financeiro do detalhe, não de texto solto.
//
//   flutter test integration_test/quote_clone_play_ui_test.dart \
//     -d macos --dart-define-from-file=env.beta.json
import 'package:eventpro/features/quotes/state/quote_form_state.dart';
import 'package:eventpro/features/quotes/widgets/quote_financial_summary.dart';
import 'package:eventpro/features/quotes/widgets/quote_line_items_section.dart';
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

const _sourceNumber = 'ORC-2026-0006';
const _sourceClient = 'Maria Vitória Oliveira Silva';

/// Recusa rodar fora de um container de homologação.
///
/// O app escreve no container do PRÓPRIO bundle id; se o binário em execução for
/// o oficial, o teste gravaria no banco real. Esta checagem roda antes de
/// qualquer toque e para o teste sem escrever nada.
Future<void> _assertHomologContainer() async {
  final support = await getApplicationSupportDirectory();
  final path = support.path;
  // ignore: avoid_print
  print('CONTAINER DO TESTE: $path');
  expect(
    path.contains('.homolog'),
    isTrue,
    reason: 'o teste só pode rodar em container de homologação; '
        'este processo está em "$path"',
  );
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration budget = const Duration(seconds: 60),
  String? because,
}) async {
  final end = DateTime.now().add(budget);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (condition()) return;
  }
  // ignore: avoid_print
  print('TEXTO NA TELA NO TIMEOUT:\n${_allText()}');
  fail('tempo esgotado esperando ${because ?? 'a condição'}');
}

String _allText() {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return '';
  final buffer = StringBuffer();
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Text) buffer.writeln(widget.data ?? '');
    element.visitChildren(visit);
  }

  visit(root);
  return buffer.toString();
}

bool _hasText(String needle) => _allText().contains(needle);

/// Composer do PLAY (identificado pelo hint, não pela posição).
Finder get _composer => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      (widget.enabled ?? true) &&
      (widget.decoration?.hintText ?? '') == 'Pergunte qualquer coisa',
);

Future<void> _openPlay(WidgetTester tester) async {
  await _pumpUntil(
    tester,
    () => find.text('DJ PRO AI').evaluate().isNotEmpty,
    because: 'a navegação do app',
  );
  await tester.tap(find.text('DJ PRO AI').last);
  await _pumpUntil(
    tester,
    () => _composer.evaluate().isNotEmpty,
    because: 'o composer do PLAY',
  );
}

Future<void> _send(WidgetTester tester, String text) async {
  expect(_composer, findsWidgets, reason: 'o composer precisa existir');
  final controller = tester.widget<TextField>(_composer.first).controller;
  await tester.tap(_composer.first);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.enterText(_composer.first, text);
  await tester.pump(const Duration(milliseconds: 200));

  final send = find.widgetWithIcon(IconButton, Icons.send);
  expect(send, findsWidgets, reason: 'o botão de enviar precisa existir');
  await tester.tap(send.last);
  await tester.pump(const Duration(milliseconds: 500));
  expect(
    controller?.text ?? '',
    isEmpty,
    reason: 'o envio precisa limpar o composer',
  );
}

/// Cartão da lista de orçamentos que contém [text].
Finder _cardContaining(String text) => find.ancestor(
  of: find.text(text).first,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is InkWell &&
        widget.key is ValueKey<String> &&
        (widget.key as ValueKey<String>).value.startsWith(
          'quote_list_item_tap_',
        ),
  ),
);

/// Resumo financeiro da rota do TOPO (a anterior continua montada na árvore).
QuoteFinancialSummaryData? _topSummary(WidgetTester tester) {
  final finder = find.byType(QuoteFinancialSummary);
  if (finder.evaluate().isEmpty) return null;
  return tester.widget<QuoteFinancialSummary>(finder.last).summary;
}

int? _topItemCount(WidgetTester tester) {
  final finder = find.byType(QuoteLineItemsSection);
  if (finder.evaluate().isEmpty) return null;
  return tester.widget<QuoteLineItemsSection>(finder.last).items.length;
}

Future<void> _goToQuotes(WidgetTester tester) async {
  await tester.tap(find.text('Orçamentos').last);
  await _pumpUntil(
    tester,
    () => find.byWidgetPredicate(
      (widget) =>
          widget is InkWell &&
          widget.key is ValueKey<String> &&
          (widget.key as ValueKey<String>).value.startsWith(
            'quote_list_item_tap_',
          ),
    ).evaluate().isNotEmpty,
    because: 'a lista de orçamentos',
  );
}

Future<void> _openCard(WidgetTester tester, Finder card) async {
  await tester.ensureVisible(card.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(card.first, warnIfMissed: false);
  await _pumpUntil(
    tester,
    () => find.byType(QuoteFinancialSummary).evaluate().isNotEmpty,
    because: 'o detalhe do orçamento',
  );
}

/// Limpa a conversa (o modelo recomeça sem o histórico anterior).
Future<void> _clearConversation(WidgetTester tester) async {
  final clear = find.byWidgetPredicate(
    (widget) =>
        widget is Tooltip && widget.message == 'Limpar conversa',
  );
  if (clear.evaluate().isEmpty) return;
  await tester.tap(
    find.descendant(of: clear.first, matching: find.byType(IconButton)).first,
  );
  await tester.pump(const Duration(seconds: 1));
}

bool _proposalIsFaithful() {
  final text = _allText();
  const expectedItems = [
    'DJ',
    'KIT ILUMINAÇÃO CÊNICA',
    'KIT PAINEL DE LED P3.9 2X3',
    'PRATICÁVEL',
    'PAR LED 18X15',
    'RIDER BANDA SIMPLIFICADO',
    'STROOBO 1000w',
    'MOVING HEAD 9R',
  ];
  return text.contains('Confirma?') &&
      text.contains('R\$ 8800,00') &&
      text.contains('R\$ 2800,00') &&
      text.contains('R\$ 6000,00') &&
      expectedItems.every(text.contains);
}

/// Clona a origem pelo chat e confirma.
///
/// O modelo já devolveu propostas incompletas (4 de 8 itens) ao reproduzir um
/// orçamento grande. A proposta é conferida ANTES de confirmar: incompleta, o
/// teste recusa e pede a correção — exatamente o que o usuário faria. Só uma
/// proposta fiel é confirmada.
Future<void> _cloneThroughChat(
  WidgetTester tester, {
  required String client,
}) async {
  await _openPlay(tester);
  await _send(
    tester,
    'Faça uma cópia do orçamento $_sourceNumber para o cliente $client, '
    'mantendo os mesmos itens, quantidades, preços, pacotes e o desconto.',
  );

  var attempt = 0;
  while (true) {
    await _pumpUntil(
      tester,
      () => _hasText('Confirma?'),
      budget: const Duration(seconds: 150),
      because: 'a proposta de confirmação',
    );
    if (_proposalIsFaithful()) break;
    attempt++;
    if (attempt > 2) {
      // ignore: avoid_print
      print('PROPOSTA RECUSADA (3 tentativas):\n${_allText()}');
      fail('o modelo não reproduziu os 8 itens do orçamento de origem');
    }
    // ignore: avoid_print
    print('PROPOSTA INCOMPLETA (tentativa $attempt) — pedindo correção');
    await _send(
      tester,
      'A cópia está incompleta: a proposta precisa ter os 8 itens do '
      '$_sourceNumber, incluindo PAR LED 18X15, RIDER BANDA SIMPLIFICADO, '
      'STROOBO 1000w e MOVING HEAD 9R, com subtotal R\$ 8.800,00, desconto '
      'R\$ 2.800,00 e total R\$ 6.000,00. Refaça a proposta completa.',
    );
  }

  // ignore: avoid_print
  print('EVIDÊNCIA UI — proposta fiel exibida (8 itens, 8800, 2800, 6000)');
  await _send(tester, 'sim');
  await _pumpUntil(
    tester,
    () => _hasText('Cópia criada') || _hasText('Rascunho criado'),
    budget: const Duration(seconds: 180),
    because: 'a confirmação da criação',
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('clonagem e edição pela interface não tocam na origem', (
    tester,
  ) async {
    await _assertHomologContainer();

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

    // ============================ FASE A =================================
    await _cloneThroughChat(tester, client: 'Teste Clonagem UI');

    await _goToQuotes(tester);
    expect(
      find.text('Teste Clonagem UI'),
      findsOneWidget,
      reason: 'a clonagem não pode duplicar o orçamento',
    );
    final cardA = _cardContaining('Teste Clonagem UI');
    final numberA =
        tester
                .widget<Text>(
                  find
                      .descendant(
                        of: cardA.first,
                        matching: find.textContaining('ORC-2026-'),
                      )
                      .first,
                )
                .data!
                .trim();
    expect(numberA, isNot(_sourceNumber));
    expect(RegExp(r'^ORC-2026-\d{4}$').hasMatch(numberA), isTrue);

    await _openCard(tester, cardA);
    expect(_topItemCount(tester), 8, reason: 'o clone tem os 8 itens');
    final summaryA = _topSummary(tester)!;
    expect(summaryA.subtotalCents, 880000);
    expect(summaryA.discountCents, 280000);
    expect(summaryA.totalCents, 600000);
    // ignore: avoid_print
    print('EVIDÊNCIA UI — clone $numberA (cliente novo): 8 itens, '
        'subtotal 880000, desconto 280000, total ${summaryA.totalCents}');

    // ============================ FASE B =================================
    // Mesmo cliente cadastrado: o clone fica editável (tem `source_client_id`).
    // Conversa limpa para o modelo recomeçar sem o histórico da fase A.
    await _goToQuotes(tester);
    await _openPlay(tester);
    await _clearConversation(tester);
    await _cloneThroughChat(tester, client: _sourceClient);

    await _goToQuotes(tester);
    expect(
      find.text(_sourceClient),
      findsNWidgets(2),
      reason: 'origem + um clone para o mesmo cliente',
    );

    // Identifica o clone pelo número: o da origem é conhecido.
    final numbers = <String>{};
    for (final element in find.textContaining('ORC-2026-').evaluate()) {
      final text = (element.widget as Text).data?.trim() ?? '';
      if (RegExp(r'^ORC-2026-\d{4}$').hasMatch(text)) numbers.add(text);
    }
    expect(numbers, contains(_sourceNumber));
    final cloneNumbers = numbers.where((number) => number != _sourceNumber);
    expect(
      cloneNumbers,
      isNotEmpty,
      reason: 'o segundo clone precisa de um número novo',
    );
    final cloneNumber = cloneNumbers.reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    // ignore: avoid_print
    print('EVIDÊNCIA UI — números na lista: ${numbers.join(', ')}');

    await _openCard(tester, _cardContaining(cloneNumber));
    expect(_topItemCount(tester), 8);
    final cloneSummary = _topSummary(tester)!;
    expect(cloneSummary.totalCents, 600000);
    expect(cloneSummary.discountCents, 280000);

    // ---- edita o clone (zera o desconto) --------------------------------
    final editButton = find.byKey(const Key('quote_detail_edit_button'));
    expect(editButton, findsOneWidget, reason: 'rascunho é editável');
    await tester.ensureVisible(editButton);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(editButton);
    await _pumpUntil(
      tester,
      () => find.byKey(const Key('quote_discount_field')).evaluate().isNotEmpty,
      budget: const Duration(seconds: 30),
      because: 'o formulário de edição',
    );

    final discountField = find.byKey(const Key('quote_discount_field'));
    await tester.ensureVisible(discountField);
    await tester.tap(discountField);
    await tester.enterText(discountField, '0');
    await tester.pump(const Duration(milliseconds: 400));

    final saveButton = find.byKey(const Key('quote_save_button'));
    expect(saveButton, findsOneWidget);
    await tester.ensureVisible(saveButton);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(saveButton);
    // O formulário só fecha com `pop(true)` depois de salvar de verdade.
    await _pumpUntil(
      tester,
      () => find.byKey(const Key('quote_save_button')).evaluate().isEmpty,
      budget: const Duration(seconds: 60),
      because: 'o formulário fechar após salvar',
    );
    expect(
      _hasText('Não foi possível atualizar o orçamento'),
      isFalse,
      reason: 'a edição precisa ser aceita pelo ERP',
    );
    await _pumpUntil(
      tester,
      () => _topSummary(tester)?.totalCents == 880000,
      budget: const Duration(seconds: 30),
      because: 'o detalhe do clone com total 8800',
    );
    // ignore: avoid_print
    print('EVIDÊNCIA UI — clone $cloneNumber editado e salvo: total 880000');

    // ---- reabre pela lista: o valor persistiu ---------------------------
    await _goToQuotes(tester);
    await _openCard(tester, _cardContaining(cloneNumber));
    final savedClone = _topSummary(tester)!;
    expect(savedClone.subtotalCents, 880000);
    expect(savedClone.discountCents, 0, reason: 'o desconto zerado persistiu');
    expect(savedClone.totalCents, 880000);
    expect(_topItemCount(tester), 8);
    // ignore: avoid_print
    print('EVIDÊNCIA UI — clone $cloneNumber relido do banco: '
        'subtotal ${savedClone.subtotalCents}, desconto '
        '${savedClone.discountCents}, total ${savedClone.totalCents}');

    // ---- a ORIGEM continua intacta --------------------------------------
    await _goToQuotes(tester);
    await _openCard(tester, _cardContaining(_sourceNumber));
    final sourceSummary = _topSummary(tester)!;
    expect(_topItemCount(tester), 8, reason: 'a origem mantém 8 itens');
    expect(sourceSummary.subtotalCents, 880000);
    expect(
      sourceSummary.discountCents,
      280000,
      reason: 'editar o clone não altera o desconto da origem',
    );
    expect(
      sourceSummary.totalCents,
      600000,
      reason: 'editar o clone não altera o total da origem',
    );
    // ignore: avoid_print
    print('EVIDÊNCIA UI — origem $_sourceNumber intacta: 8 itens, '
        'desconto ${sourceSummary.discountCents}, '
        'total ${sourceSummary.totalCents}');
  }, timeout: const Timeout(Duration(minutes: 15)));
}
