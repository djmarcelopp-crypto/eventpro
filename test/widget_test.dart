import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/formatting/brazilian_date_format.dart';
import 'package:eventpro/core/theme/app_colors.dart';
import 'package:eventpro/core/widgets/app_date_field.dart';
import 'package:eventpro/features/clients/data/exceptions/cep_lookup_exception.dart';
import 'package:eventpro/features/clients/data/exceptions/cnpj_lookup_exception.dart';
import 'package:eventpro/features/clients/providers/cep_lookup_provider.dart';
import 'package:eventpro/features/clients/providers/cnpj_lookup_provider.dart';
import 'package:eventpro/features/clients/widgets/client_list_item.dart';
import 'package:eventpro/features/clients/client_list_feedback.dart';
import 'package:eventpro/features/catalog/catalog_list_feedback.dart';
import 'package:eventpro/features/dashboard/widgets/dashboard_shortcut_card.dart';
import 'package:eventpro/features/quotes/widgets/quote_list_item.dart';
import 'package:eventpro/main.dart';

import 'features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import 'features/catalog/fakes/catalog_repository_test_overrides.dart';
import 'features/clients/fakes/client_repository_test_overrides.dart';
import 'features/clients/fakes/fake_cep_lookup_service.dart';
import 'features/clients/fakes/fake_cnpj_lookup_service.dart';
import 'features/contracts/fakes/contracts_repository_test_overrides.dart';
import 'features/quotes/fakes/quote_repository_test_overrides.dart';
import 'features/settings/fakes/company_profile_repository_test_overrides.dart';

Widget _createTestApp({List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: [
      ...clientRepositoryOverrides(),
      ...companyProfileRepositoryOverrides(),
      ...catalogRepositoryOverrides(),
      ...contractBootstrapOverrides(),
      ...quoteRepositoryOverrides(),
      ...agendaBlockRepositoryOverrides(),
      ...overrides,
    ],
    child: const EventProApp(),
  );
}

Future<void> _pumpAppFromSplash(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(_createTestApp(overrides: overrides));
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
}

/// Entra no app: abertura → login → painel.
///
/// A abertura deixou de ir direto ao painel quando a tela de Login entrou na
/// identidade visual; o fluxo agora tem um passo a mais, e todos os testes que
/// abriam o painel passam por aqui.
Future<void> _enterApp(WidgetTester tester) async {
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
  final loginEnter = find.byKey(const Key('login_entrar'));
  if (loginEnter.evaluate().isNotEmpty) {
    await tester.tap(loginEnter);
    await tester.pumpAndSettle();
  }
}

Future<void> _tapDashboardModule(WidgetTester tester, String label) async {
  // A barra inferior repete o rótulo dos módulos: o toque tem de ser no cartão
  // da grade do Painel, não no atalho da barra.
  final card = find.widgetWithText(DashboardShortcutCard, label);
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(card);
  await tester.pumpAndSettle();
}

Future<void> _openClientsScreen(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  await _pumpAppFromSplash(tester, overrides: overrides);

  await _enterApp(tester);
  await tester.pumpAndSettle();

  await _tapDashboardModule(tester, 'Clientes');
}

/// Cabeçalho premium da tela de Clientes: o título "Clientes" vive na AppBar
/// (a contagem saiu do topo, e o lockup OPPER PRO deixou a tela).
void _expectClientsHeaderTitle() {
  expect(find.text('COMERCIAL'), findsOneWidget);
  expect(
    find.descendant(of: find.byType(AppBar), matching: find.text('Clientes')),
    findsOneWidget,
  );
}

Future<void> _openNewClientForm(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  await _openClientsScreen(tester, overrides: overrides);

  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.tap(find.text('Novo cliente'));
  await tester.pumpAndSettle();
}

Future<void> _selectCompanyAndEnterCnpj(WidgetTester tester) async {
  await tester.tap(find.text('Pessoa Jurídica'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byKey(const Key('client_document_field')),
    '11222333000181',
  );
  await tester.pumpAndSettle();
}

Future<void> _tapCatalogSave(WidgetTester tester) async {
  final saveButton = find.byKey(const Key('catalog_save_button'));
  final formScrollable = find.ancestor(
    of: saveButton,
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(saveButton, 800, scrollable: formScrollable);
  await tester.pumpAndSettle();
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

/// The catalog list opens with the PACOTES filter selected, so the new-item
/// form starts with "Pacote". Selecting "Equipamento" lets the integration
/// flows keep creating equipment items.
Future<void> _selectCatalogEquipmentType(WidgetTester tester) async {
  final segment = find.text('Equipamento');
  await tester.ensureVisible(segment);
  await tester.pumpAndSettle();
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

Future<void> _tapSave(WidgetTester tester) async {
  final saveButton = find.byKey(const Key('client_save_button'));
  final formScrollable = find.ancestor(
    of: saveButton,
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(saveButton, 800, scrollable: formScrollable);
  await tester.pumpAndSettle();
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

Future<void> _openQuotesScreen(WidgetTester tester) async {
  await _pumpAppFromSplash(tester);

  await _enterApp(tester);
  await tester.pumpAndSettle();

  // Desde a Prioridade 1 da diretriz visual (barra inferior da prancha master),
  // o rótulo "Orçamentos" existe em DOIS lugares legítimos: o cartão da Visão
  // Geral e o item da barra inferior. Este teste quer o CARTÃO da Visão Geral,
  // então o finder fica restrito à área de conteúdo do dashboard — preciso por
  // escopo, sem afrouxar a asserção (não é `first`/`findsWidgets`).
  final content = find.byKey(const Key('dashboard_operations_scroll'));
  final quotesCard = content.evaluate().isEmpty
      ? find.text('Orçamentos')
      : find.descendant(of: content, matching: find.text('Orçamentos'));
  await tester.ensureVisible(quotesCard);
  await tester.pumpAndSettle();
  await tester.tap(quotesCard);
  await tester.pumpAndSettle();
}

Future<void> _openNewQuoteForm(WidgetTester tester) async {
  await _openQuotesScreen(tester);

  await tester.tap(find.byKey(const Key('quotes_new_quote_button')));
  await tester.pumpAndSettle();

  expect(find.text('Novo orçamento'), findsOneWidget);
}

Future<void> _tapQuoteSave(WidgetTester tester) async {
  final saveButton = find.byKey(const Key('quote_save_button'));
  final formScrollable = find.ancestor(
    of: saveButton,
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(saveButton, 800, scrollable: formScrollable);
  await tester.pumpAndSettle();
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

Future<void> _seedClientAndCatalogItem(WidgetTester tester) async {
  await _pumpAppFromSplash(tester);

  await _enterApp(tester);
  await tester.pumpAndSettle();

  await _tapDashboardModule(tester, 'Clientes');
  await tester.pumpAndSettle();
  await tester.tap(find.text('Novo cliente'));
  await tester.pumpAndSettle();
  await _fillRequiredFields(tester);
  await _tapSave(tester);
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('client_back_button')));
  await tester.pumpAndSettle();

  await _tapDashboardModule(tester, 'Catálogo');
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('catalog_new_item_button')));
  await tester.pumpAndSettle();
  await _selectCatalogEquipmentType(tester);
  await tester.enterText(
    find.byKey(const Key('catalog_name_field')),
    'Mesa de som',
  );
  await tester.enterText(find.byKey(const Key('catalog_price_field')), '1500');
  await _tapCatalogSave(tester);
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('catalog_brand_logo')));
  await tester.pumpAndSettle();
}

Future<void> _selectQuoteClient(
  WidgetTester tester, {
  String name = 'Maria Silva',
}) async {
  await tester.tap(find.byKey(const Key('quote_select_client_button')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

Future<void> _addQuoteCatalogItem(
  WidgetTester tester, {
  String name = 'Mesa de som',
}) async {
  await tester.tap(find.byKey(const Key('quote_add_catalog_item_button')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('quote_catalog_add_selected_button')));
  await tester.pumpAndSettle();
}

String _quoteSummaryValue(WidgetTester tester, String key) {
  final row = find.byKey(Key(key));
  final valueText = find.descendant(of: row, matching: find.byType(Text));
  return tester.widget<Text>(valueText.last).data!;
}

Future<void> _prepareQuoteFormWithSubtotal(
  WidgetTester tester, {
  String price = '100,00',
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await _seedClientAndCatalogItem(tester);
  await _openNewQuoteForm(tester);
  await _selectQuoteClient(tester);
  await _addQuoteCatalogItem(tester);

  await tester.enterText(
    find.byKey(const Key('quote_line_price_line_1')),
    price,
  );
  await tester.pumpAndSettle();
}

Future<void> _fillRequiredFields(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('client_name_field')),
    'Maria Silva',
  );
  await tester.enterText(
    find.byKey(const Key('client_whatsapp_field')),
    '67981495959',
  );
}

Future<void> _createClientAndOpenDetail(WidgetTester tester) async {
  await _openNewClientForm(tester);
  await _fillRequiredFields(tester);
  await tester.enterText(
    find.byKey(const Key('client_document_field')),
    '52998224725',
  );
  await _tapSave(tester);

  await tester.tap(find.text('Maria Silva').first);
  await tester.pumpAndSettle();
}

Future<void> _createCatalogItemAndOpenDetail(WidgetTester tester) async {
  await _pumpAppFromSplash(tester);

  await _enterApp(tester);
  await tester.pumpAndSettle();

  await _tapDashboardModule(tester, 'Catálogo');
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('catalog_new_item_button')));
  await tester.pumpAndSettle();
  await _selectCatalogEquipmentType(tester);

  await tester.enterText(
    find.byKey(const Key('catalog_name_field')),
    'Mesa de som',
  );
  await tester.enterText(find.byKey(const Key('catalog_price_field')), '1500');
  await _tapCatalogSave(tester);
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('catalog_filter_all')));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Mesa de som'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('EventPro inicia corretamente', (WidgetTester tester) async {
    await tester.pumpWidget(_createTestApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('eventpro_brand_logo_splash')), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('Aplicativo usa locale pt-BR', (WidgetTester tester) async {
    await tester.pumpWidget(_createTestApp());
    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.locale, EventProApp.locale);
    expect(materialApp.supportedLocales, contains(EventProApp.locale));
  });

  testWidgets('Navega para Clientes e volta ao Dashboard', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_createTestApp());
    await tester.pumpAndSettle();

    await _enterApp(tester);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );

    await _tapDashboardModule(tester, 'Clientes');
    await tester.pumpAndSettle();

    expect(find.text('Nenhum cliente cadastrado'), findsOneWidget);
    expect(find.text('Novo cliente'), findsOneWidget);

    await tester.tap(find.byKey(const Key('client_back_button')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );
    expect(find.text('Módulos'), findsOneWidget);
  });

  testWidgets('Navega para Catálogo e volta ao Dashboard', (
    WidgetTester tester,
  ) async {
    await _pumpAppFromSplash(tester);

    await _enterApp(tester);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );

    await _tapDashboardModule(tester, 'Catálogo');
    await tester.pumpAndSettle();

    expect(find.text('Nenhum item no catálogo'), findsOneWidget);
    expect(find.text('Novo item'), findsWidgets);
    expect(
      find.byKey(const Key('catalog_item_image_placeholder')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('catalog_brand_logo')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );
    expect(find.text('Módulos'), findsOneWidget);
  });

  testWidgets('Navega para formulário Novo item do Catálogo', (
    WidgetTester tester,
  ) async {
    await _pumpAppFromSplash(tester);

    await _enterApp(tester);
    await tester.pumpAndSettle();

    await _tapDashboardModule(tester, 'Catálogo');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('catalog_new_item_button')));
    await tester.pumpAndSettle();

    expect(find.text('Novo item'), findsOneWidget);
    expect(find.byKey(const Key('catalog_name_field')), findsOneWidget);
    expect(find.byKey(const Key('catalog_price_field')), findsOneWidget);
    expect(find.text('Preço (R\$)'), findsOneWidget);
    expect(find.text('Salvar'), findsOneWidget);
  });

  testWidgets('Cadastra item no Catálogo e exibe na listagem', (
    WidgetTester tester,
  ) async {
    await _pumpAppFromSplash(tester);

    await _enterApp(tester);
    await tester.pumpAndSettle();

    await _tapDashboardModule(tester, 'Catálogo');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('catalog_new_item_button')));
    await tester.pumpAndSettle();
    await _selectCatalogEquipmentType(tester);

    await tester.enterText(
      find.byKey(const Key('catalog_name_field')),
      'Mesa de som',
    );
    await tester.enterText(
      find.byKey(const Key('catalog_price_field')),
      '1500',
    );

    await _tapCatalogSave(tester);

    await tester.tap(find.byKey(const Key('catalog_filter_all')));
    await tester.pumpAndSettle();

    expect(find.text('CATÁLOGO • 1'), findsOneWidget);
    expect(find.text('Mesa de som'), findsOneWidget);
    expect(find.text('R\$ 1.500,00'), findsOneWidget);
    expect(find.text('Item cadastrado com sucesso'), findsOneWidget);
    expect(find.byKey(const Key('catalog_scroll')), findsOneWidget);
  });

  testWidgets(
    'Dashboard → Catálogo → Novo item → Salvar → Catálogo → Voltar → Dashboard',
    (WidgetTester tester) async {
      await _pumpAppFromSplash(tester);

      await _enterApp(tester);
      await tester.pumpAndSettle();

      await _tapDashboardModule(tester, 'Catálogo');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalog_new_item_button')));
      await tester.pumpAndSettle();
      await _selectCatalogEquipmentType(tester);

      await tester.enterText(
        find.byKey(const Key('catalog_name_field')),
        'Caixa de som',
      );
      await tester.enterText(
        find.byKey(const Key('catalog_price_field')),
        '2000',
      );
      await _tapCatalogSave(tester);

      expect(find.text('CATÁLOGO • 1'), findsOneWidget);
      expect(find.text('Item cadastrado com sucesso'), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalog_brand_logo')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('eventpro_brand_logo_dashboard')),
        findsOneWidget,
      );
      expect(find.text('Módulos'), findsOneWidget);
    },
  );

  testWidgets('Catálogo sem pilha volta ao Dashboard pelo fallback', (
    WidgetTester tester,
  ) async {
    await _pumpAppFromSplash(tester);

    await _enterApp(tester);
    await tester.pumpAndSettle();

    AppRouter.router.go(AppRoutes.catalog);
    await tester.pumpAndSettle();

    expect(find.text('CATÁLOGO • 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog_brand_logo')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );
    expect(find.text('Módulos'), findsOneWidget);
  });

  testWidgets('Exibe card Orçamentos no Dashboard', (
    WidgetTester tester,
  ) async {
    await _pumpAppFromSplash(tester);

    await _enterApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Orçamentos'), findsOneWidget);
    expect(find.text('Crie e envie propostas'), findsOneWidget);
  });

  testWidgets('Navega para Orçamentos e volta ao Dashboard', (
    WidgetTester tester,
  ) async {
    await _pumpAppFromSplash(tester);

    await _enterApp(tester);
    await tester.pumpAndSettle();

    final quotesCard = find.text('Orçamentos');
    await tester.ensureVisible(quotesCard);
    await tester.pumpAndSettle();
    await tester.tap(quotesCard);
    await tester.pumpAndSettle();

    expect(find.textContaining('ORÇAMENTOS'), findsOneWidget);
    expect(find.text('Nenhum orçamento cadastrado'), findsOneWidget);
    expect(
      find.text(
        'Crie orçamentos profissionais com clientes e itens do catálogo',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('quotes_new_quote_button')), findsOneWidget);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );
    expect(find.text('Módulos'), findsOneWidget);
  });

  testWidgets('Orçamentos sem pilha volta ao Dashboard pelo fallback', (
    WidgetTester tester,
  ) async {
    await _pumpAppFromSplash(tester);

    await _enterApp(tester);
    await tester.pumpAndSettle();

    AppRouter.router.go(AppRoutes.quotes);
    await tester.pumpAndSettle();

    expect(find.textContaining('ORÇAMENTOS'), findsOneWidget);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );
    expect(find.text('Módulos'), findsOneWidget);
  });

  testWidgets('Abre formulário Novo orçamento', (WidgetTester tester) async {
    await _openNewQuoteForm(tester);

    expect(find.byKey(const Key('quote_client_section')), findsOneWidget);
    expect(find.byKey(const Key('quote_items_section')), findsOneWidget);
    expect(find.byKey(const Key('quote_save_button')), findsOneWidget);
    expect(find.text('Salvar rascunho'), findsOneWidget);
    expect(
      find.byKey(const Key('quote_save_and_generate_pdf_button')),
      findsOneWidget,
    );
    expect(find.text('Salvar e gerar PDF'), findsOneWidget);
  });

  testWidgets('Cancelar diálogo de descarte permanece no formulário', (
    WidgetTester tester,
  ) async {
    await _openNewQuoteForm(tester);

    await tester.enterText(
      find.byKey(const Key('quote_notes_field')),
      'Observação de teste',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();

    expect(find.text('Descartar alterações?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quote_discard_cancel_button')));
    await tester.pumpAndSettle();

    expect(find.text('Novo orçamento'), findsOneWidget);
    expect(find.text('Observação de teste'), findsOneWidget);
  });

  testWidgets('Confirmar descarte sai em uma única tentativa', (
    WidgetTester tester,
  ) async {
    await _openNewQuoteForm(tester);

    await tester.enterText(
      find.byKey(const Key('quote_notes_field')),
      'Observação de teste',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('quote_discard_confirm_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('ORÇAMENTOS'), findsOneWidget);
    expect(find.byKey(const Key('quote_form_scroll')), findsNothing);
    expect(find.text('Descartar alterações?'), findsNothing);
  });

  testWidgets('Salva orçamento como rascunho e exibe na listagem', (
    WidgetTester tester,
  ) async {
    await _prepareQuoteFormWithSubtotal(tester, price: '1.500,00');
    await _tapQuoteSave(tester);
    await tester.pump();
    await tester.pump();

    expect(find.text('Orçamento salvo como rascunho'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.textContaining('ORÇAMENTOS'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('quotes_list')), findsOneWidget);
    expect(find.text('Maria Silva'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(QuoteListItem),
        matching: find.text('Rascunho'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Resumo financeiro atualiza desconto e frete em tempo real', (
    WidgetTester tester,
  ) async {
    await _prepareQuoteFormWithSubtotal(tester);

    expect(_quoteSummaryValue(tester, 'quote_summary_subtotal'), 'R\$ 100,00');
    expect(_quoteSummaryValue(tester, 'quote_summary_discount'), 'R\$ 0,00');
    expect(_quoteSummaryValue(tester, 'quote_summary_freight'), 'R\$ 0,00');
    expect(_quoteSummaryValue(tester, 'quote_summary_total'), 'R\$ 100,00');

    final discountField = find.byKey(const Key('quote_discount_field'));
    final freightField = find.byKey(const Key('quote_freight_field'));

    for (final text in ['1', '10', '10,', '10,0', '10,00']) {
      await tester.enterText(discountField, text);
      await tester.pump();
    }

    expect(_quoteSummaryValue(tester, 'quote_summary_discount'), 'R\$ 10,00');
    expect(_quoteSummaryValue(tester, 'quote_summary_total'), 'R\$ 90,00');

    for (final text in ['5', '5,', '5,0', '5,00']) {
      await tester.enterText(freightField, text);
      await tester.pump();
    }

    expect(_quoteSummaryValue(tester, 'quote_summary_freight'), 'R\$ 5,00');
    expect(_quoteSummaryValue(tester, 'quote_summary_total'), 'R\$ 95,00');

    await tester.enterText(discountField, '');
    await tester.pump();

    expect(_quoteSummaryValue(tester, 'quote_summary_discount'), 'R\$ 0,00');
    expect(_quoteSummaryValue(tester, 'quote_summary_total'), 'R\$ 105,00');

    await tester.enterText(freightField, '');
    await tester.pump();

    expect(_quoteSummaryValue(tester, 'quote_summary_freight'), 'R\$ 0,00');
    expect(_quoteSummaryValue(tester, 'quote_summary_total'), 'R\$ 100,00');
    expect(find.text('Salvar rascunho'), findsOneWidget);
  });

  testWidgets('Abre detalhes ao tocar item no Catálogo', (
    WidgetTester tester,
  ) async {
    await _createCatalogItemAndOpenDetail(tester);

    expect(find.byKey(const Key('catalog_edit_button')), findsOneWidget);
    expect(find.text('- Equipamentos'), findsOneWidget);
    expect(find.text('R\$ 1.500,00'), findsOneWidget);
    expect(find.text('• Ativo'), findsOneWidget);
  });

  testWidgets('Edita item do Catálogo e retorna com feedback', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _createCatalogItemAndOpenDetail(tester);

    await tester.tap(find.byKey(const Key('catalog_edit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Editar item'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('catalog_name_field')),
      'Mesa atualizada',
    );
    await _tapCatalogSave(tester);
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.text('CATÁLOGO • 1'), findsOneWidget);
    expect(find.text('Mesa atualizada'), findsOneWidget);
    expect(find.text('Item atualizado com sucesso'), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog_brand_logo')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );
    expect(find.text('Módulos'), findsOneWidget);
  });

  testWidgets(
    'Dashboard → Catálogo → Detalhes → Editar → Salvar → voltar até Dashboard',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpAppFromSplash(tester);

      await _enterApp(tester);
      await tester.pumpAndSettle();

      await _tapDashboardModule(tester, 'Catálogo');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalog_new_item_button')));
      await tester.pumpAndSettle();
      await _selectCatalogEquipmentType(tester);

      await tester.enterText(
        find.byKey(const Key('catalog_name_field')),
        'Painel LED',
      );
      await tester.enterText(
        find.byKey(const Key('catalog_price_field')),
        '3500',
      );
      await _tapCatalogSave(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalog_filter_all')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Painel LED'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalog_edit_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('catalog_name_field')),
        'Painel LED atualizado',
      );
      await _tapCatalogSave(tester);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text('CATÁLOGO • 1'), findsOneWidget);
      expect(find.text('Painel LED atualizado'), findsOneWidget);
      expect(find.text('Item atualizado com sucesso'), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalog_brand_logo')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('eventpro_brand_logo_dashboard')),
        findsOneWidget,
      );
      expect(find.text('Módulos'), findsOneWidget);
    },
  );

  testWidgets('Exibe feedback global após atualização do catálogo', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_createTestApp());
    await tester.pumpAndSettle();

    CatalogListFeedbackPresenter.showSnackBar(CatalogListFeedback.updated);
    await tester.pump();

    expect(find.text('Item atualizado com sucesso'), findsOneWidget);
  });

  testWidgets('Navega para o formulário Novo cliente', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    expect(find.text('Pessoa Física'), findsOneWidget);
    expect(find.text('Pessoa Jurídica'), findsOneWidget);
    expect(find.byKey(const Key('client_name_field')), findsOneWidget);
    expect(find.byKey(const Key('client_whatsapp_field')), findsOneWidget);
    expect(find.text('Logradouro'), findsOneWidget);
    expect(find.text('Observações internas'), findsOneWidget);
    expect(find.text('Salvar'), findsOneWidget);
  });

  testWidgets('Valida campos obrigatórios do formulário', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await _tapSave(tester);

    expect(find.text('Informe o nome do cliente'), findsOneWidget);
    expect(find.byKey(const Key('client_contact_error')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('client_name_field')),
      'Maria Silva',
    );
    await _tapSave(tester);

    expect(
      find.text('Informe pelo menos um contato: telefone, WhatsApp ou e-mail.'),
      findsOneWidget,
    );
  });

  testWidgets('Salva com somente telefone preenchido', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_name_field')),
      'Maria Silva',
    );
    await tester.enterText(
      find.byKey(const Key('client_phone_field')),
      '6732321234',
    );
    await _tapSave(tester);

    _expectClientsHeaderTitle();
    expect(find.text('Maria Silva'), findsWidgets);
    expect(
      find.text('Informe pelo menos um contato: telefone, WhatsApp ou e-mail.'),
      findsNothing,
    );
  });

  testWidgets('Salva com somente e-mail preenchido', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_name_field')),
      'Maria Silva',
    );
    await tester.enterText(
      find.byKey(const Key('client_email_field')),
      'maria@email.com',
    );
    await _tapSave(tester);

    _expectClientsHeaderTitle();
    expect(find.text('Maria Silva'), findsWidgets);
  });

  testWidgets('Remove mensagem de contato ao preencher um campo', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_name_field')),
      'Maria Silva',
    );
    await _tapSave(tester);

    expect(find.byKey(const Key('client_contact_error')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('client_email_field')),
      'maria@email.com',
    );
    await tester.pump();

    expect(find.byKey(const Key('client_contact_error')), findsNothing);
  });

  testWidgets('Prioriza erro específico de e-mail inválido', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_name_field')),
      'Maria Silva',
    );
    await tester.enterText(
      find.byKey(const Key('client_email_field')),
      'email-invalido',
    );
    await _tapSave(tester);

    expect(find.text('E-mail inválido'), findsOneWidget);
    expect(find.byKey(const Key('client_contact_error')), findsNothing);
  });

  testWidgets('Oculta aniversário em Pessoa Jurídica', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    expect(find.byKey(const Key('client_birthday_field')), findsOneWidget);

    await tester.tap(find.text('Pessoa Jurídica'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('client_birthday_field')), findsNothing);
  });

  testWidgets('Valida e-mail somente quando preenchido', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await _fillRequiredFields(tester);
    await tester.enterText(
      find.byKey(const Key('client_email_field')),
      'email-invalido',
    );

    await _tapSave(tester);

    expect(find.text('E-mail inválido'), findsOneWidget);
  });

  testWidgets('Alterna documento entre CPF e CNPJ', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    expect(find.text('CPF'), findsOneWidget);
    expect(find.byKey(const Key('cnpj_lookup_hint')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('client_document_field')),
        matching: find.byIcon(Icons.search),
      ),
      findsNothing,
    );

    await tester.tap(find.text('Pessoa Jurídica'));
    await tester.pumpAndSettle();

    expect(find.text('CNPJ'), findsOneWidget);
    expect(find.text('CPF'), findsNothing);
    expect(
      find.text('Digite o CNPJ para buscar os dados da empresa'),
      findsOneWidget,
    );
    expect(
      find.text('A busca automática será liberada após um CNPJ válido.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('client_document_field')),
        matching: find.byIcon(Icons.search),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Exibe aviso de observações internas', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    expect(
      find.text('Esta informação não aparece no orçamento.'),
      findsOneWidget,
    );
  });

  testWidgets('Converte UF para maiúsculas', (WidgetTester tester) async {
    await _openNewClientForm(tester);

    await tester.enterText(find.byKey(const Key('client_state_field')), 'sp');
    await tester.pumpAndSettle();

    expect(find.text('SP'), findsOneWidget);
  });

  testWidgets('Cadastra cliente e retorna para a lista', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await _fillRequiredFields(tester);
    await tester.enterText(
      find.byKey(const Key('client_document_field')),
      '52998224725',
    );
    await _tapSave(tester);

    expect(find.text('Cliente cadastrado com sucesso'), findsOneWidget);
    expect(find.text('Maria Silva'), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(ClientListItem),
        matching: find.text('PF'),
      ),
      findsWidgets,
    );
    expect(find.text('+55 (67) 98149-5959'), findsWidgets);
    expect(find.text('Salvar'), findsNothing);
  });

  testWidgets('Não exibe observações internas no card da lista', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await _fillRequiredFields(tester);
    await tester.enterText(
      find.byKey(const Key('client_notes_field')),
      'Observação secreta da equipe',
    );
    await _tapSave(tester);

    expect(find.text('Maria Silva'), findsWidgets);
    expect(find.text('Observação secreta da equipe'), findsNothing);
  });

  testWidgets('Data de aniversário inicia vazia', (WidgetTester tester) async {
    await _openNewClientForm(tester);

    final birthdayField = find.descendant(
      of: find.byKey(const Key('client_birthday_field')),
      matching: find.byType(TextFormField),
    );

    expect(
      tester.widget<TextFormField>(birthdayField).controller?.text ?? '',
      isEmpty,
    );
  });

  testWidgets('Seleciona data de aniversário pelo calendário compartilhado', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.tap(
      find.byKey(const Key('client_birthday_field_calendar_button')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppDatePickerDialog), findsOneWidget);

    await tester.tap(find.byKey(const Key('app_date_picker_dialog_confirm')));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final expectedDate = BrazilianDateFormat.format(
      DateTime(now.year, now.month, now.day),
    );

    expect(find.text(expectedDate), findsOneWidget);
  });

  testWidgets('Aceita digitação direta da data de aniversário', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_birthday_field')),
      '20051990',
    );
    await tester.pumpAndSettle();

    expect(find.text('20/05/1990'), findsOneWidget);

    await tester.tap(find.byKey(const Key('client_name_field')));
    await tester.pumpAndSettle();

    // The field always keeps DD/MM/AAAA after commit/blur; long-form
    // presentation (e.g. ClientDateFormatter.formatBirthday) is reserved for
    // read-only summaries, not this editable field.
    expect(find.text('20/05/1990'), findsOneWidget);
  });

  testWidgets('Não exibe botão de consulta CNPJ em Pessoa Física', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    expect(find.byKey(const Key('cnpj_lookup_button')), findsNothing);
    expect(find.byKey(const Key('cnpj_lookup_hint')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('client_document_field')),
        matching: find.byIcon(Icons.search),
      ),
      findsNothing,
    );
  });

  testWidgets('Exibe orientação de busca CNPJ em PJ antes de CNPJ válido', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.tap(find.text('Pessoa Jurídica'));
    await tester.pumpAndSettle();

    expect(
      find.text('Digite o CNPJ para buscar os dados da empresa'),
      findsOneWidget,
    );
    expect(
      find.text('A busca automática será liberada após um CNPJ válido.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    expect(find.byKey(const Key('cnpj_lookup_button')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('client_document_field')),
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsNothing,
    );
  });

  testWidgets('Mantém orientação inicial com CNPJ inválido de 14 dígitos', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.tap(find.text('Pessoa Jurídica'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('client_document_field')),
      '12345678000199',
    );
    await tester.pumpAndSettle();

    expect(
      find.text('A busca automática será liberada após um CNPJ válido.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('cnpj_lookup_button')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('client_document_field')),
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsNothing,
    );
  });

  testWidgets('Exibe botão de consulta CNPJ em PJ com 14 dígitos', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);
    await _selectCompanyAndEnterCnpj(tester);

    expect(find.byKey(const Key('cnpj_lookup_button')), findsOneWidget);
    expect(find.text('Buscar dados da empresa'), findsOneWidget);
    expect(
      find.text('CNPJ válido. Você já pode buscar os dados da empresa.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('client_document_field')),
        matching: find.byIcon(Icons.search),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('client_document_field')),
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsWidgets,
    );
  });

  testWidgets('Preenche formulário após consulta CNPJ bem-sucedida', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(
      tester,
      overrides: [
        cnpjLookupServiceProvider.overrideWithValue(FakeCnpjLookupService()),
      ],
    );
    await _selectCompanyAndEnterCnpj(tester);

    await tester.tap(find.byKey(const Key('cnpj_lookup_button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Dados da empresa carregados. Revise antes de salvar.'),
      findsOneWidget,
    );

    final nameField = find.descendant(
      of: find.byKey(const Key('client_name_field')),
      matching: find.byType(TextFormField),
    );
    expect(
      tester.widget<TextFormField>(nameField).controller?.text,
      'Empresa Ficticia LTDA',
    );

    final tradeNameField = find.descendant(
      of: find.byKey(const Key('client_trade_name_field')),
      matching: find.byType(TextFormField),
    );
    expect(
      tester.widget<TextFormField>(tradeNameField).controller?.text,
      'Marca Ficticia',
    );
  });

  testWidgets('Exibe erro quando consulta CNPJ retorna 404', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(
      tester,
      overrides: [
        cnpjLookupServiceProvider.overrideWithValue(
          FakeCnpjLookupService(
            exception: const CnpjLookupException(CnpjLookupFailure.notFound),
          ),
        ),
      ],
    );
    await _selectCompanyAndEnterCnpj(tester);

    await tester.tap(find.byKey(const Key('cnpj_lookup_button')));
    await tester.pumpAndSettle();

    expect(find.text('Empresa não encontrada para este CNPJ'), findsOneWidget);
  });

  testWidgets('Mostra loading durante consulta CNPJ', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(
      tester,
      overrides: [
        cnpjLookupServiceProvider.overrideWithValue(
          FakeCnpjLookupService(delay: const Duration(milliseconds: 500)),
        ),
      ],
    );
    await _selectCompanyAndEnterCnpj(tester);

    await tester.tap(find.byKey(const Key('cnpj_lookup_button')));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('Lista PJ com nome fantasia como título principal', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(
      tester,
      overrides: [
        cnpjLookupServiceProvider.overrideWithValue(FakeCnpjLookupService()),
      ],
    );
    await _selectCompanyAndEnterCnpj(tester);

    await tester.tap(find.byKey(const Key('cnpj_lookup_button')));
    await tester.pumpAndSettle();

    await _tapSave(tester);

    expect(find.text('Marca Ficticia'), findsWidgets);
    expect(find.text('Empresa Ficticia LTDA'), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(ClientListItem),
        matching: find.text('PJ • Cidade Exemplo/SP'),
      ),
      findsWidgets,
    );
  });

  testWidgets('Exibe campo Telefone, checkbox e WhatsApp com ícones', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    expect(find.byKey(const Key('client_phone_field')), findsOneWidget);
    expect(
      find.byKey(const Key('client_also_whatsapp_checkbox')),
      findsOneWidget,
    );
    expect(find.text('Este número também é WhatsApp'), findsOneWidget);
    expect(find.byKey(const Key('client_whatsapp_field')), findsOneWidget);
    expect(find.byIcon(Icons.phone), findsOneWidget);
    expect(find.byIcon(Icons.chat), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('client_whatsapp_field')),
        matching: find.byWidgetPredicate((widget) {
          if (widget is! FaIcon || widget.color != AppColors.whatsapp) {
            return false;
          }
          return widget.icon?.codePoint == FontAwesomeIcons.whatsapp.codePoint;
        }),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Checkbox copia celular válido para WhatsApp', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_phone_field')),
      '67981495959',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('client_also_whatsapp_checkbox')));
    await tester.pumpAndSettle();

    final whatsAppField = find.descendant(
      of: find.byKey(const Key('client_whatsapp_field')),
      matching: find.byType(TextFormField),
    );
    expect(
      tester.widget<TextFormField>(whatsAppField).controller?.text,
      '+55 (67) 98149-5959',
    );
  });

  testWidgets('Checkbox com telefone fixo não copia WhatsApp', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_phone_field')),
      '6732321234',
    );
    await tester.enterText(
      find.byKey(const Key('client_whatsapp_field')),
      '67999998888',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('client_also_whatsapp_checkbox')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Telefone fixo não pode ser usado como WhatsApp'),
      findsOneWidget,
    );

    final whatsAppField = find.descendant(
      of: find.byKey(const Key('client_whatsapp_field')),
      matching: find.byType(TextFormField),
    );
    expect(
      tester.widget<TextFormField>(whatsAppField).controller?.text,
      contains('99999'),
    );
  });

  testWidgets('Desmarcar checkbox não apaga WhatsApp digitado', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    await tester.enterText(
      find.byKey(const Key('client_phone_field')),
      '67981495959',
    );
    await tester.enterText(
      find.byKey(const Key('client_whatsapp_field')),
      '67999998888',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('client_also_whatsapp_checkbox')));
    await tester.pumpAndSettle();

    final checkbox = tester.widget<CheckboxListTile>(
      find.byKey(const Key('client_also_whatsapp_checkbox')),
    );
    expect(checkbox.value, isTrue);

    await tester.tap(find.byKey(const Key('client_also_whatsapp_checkbox')));
    await tester.pumpAndSettle();

    final whatsAppField = find.descendant(
      of: find.byKey(const Key('client_whatsapp_field')),
      matching: find.byType(TextFormField),
    );
    expect(
      tester.widget<TextFormField>(whatsAppField).controller?.text,
      '+55 (67) 98149-5959',
    );
  });

  testWidgets('Exibe botão de busca de CEP com 8 dígitos', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);

    expect(find.byKey(const Key('cep_lookup_button')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('client_postal_code_field')),
      '79002050',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('cep_lookup_button')), findsOneWidget);
    expect(find.text('Buscar endereço'), findsOneWidget);
  });

  testWidgets('Preenche endereço após busca de CEP bem-sucedida', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(
      tester,
      overrides: [
        cepLookupServiceProvider.overrideWithValue(FakeCepLookupService()),
      ],
    );

    await tester.enterText(
      find.byKey(const Key('client_postal_code_field')),
      '79002050',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cep_lookup_button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Endereço carregado. Revise antes de salvar.'),
      findsOneWidget,
    );

    final streetField = find.descendant(
      of: find.byKey(const Key('client_street_field')),
      matching: find.byType(TextFormField),
    );
    expect(
      tester.widget<TextFormField>(streetField).controller?.text,
      'Rua Exemplo',
    );
  });

  testWidgets('Exibe erro de CEP sem bloquear cadastro manual', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(
      tester,
      overrides: [
        cepLookupServiceProvider.overrideWithValue(
          FakeCepLookupService(
            exception: const CepLookupException(CepLookupFailure.notFound),
          ),
        ),
      ],
    );

    await _fillRequiredFields(tester);

    await tester.enterText(
      find.byKey(const Key('client_postal_code_field')),
      '79002050',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cep_lookup_button')));
    await tester.pumpAndSettle();

    expect(find.text('CEP não encontrado'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('client_street_field')),
      800,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const Key('client_street_field')),
      'Rua Manual',
    );
    await tester.pumpAndSettle();

    final streetField = find.descendant(
      of: find.byKey(const Key('client_street_field')),
      matching: find.byType(TextFormField),
    );
    expect(
      tester.widget<TextFormField>(streetField).controller?.text,
      'Rua Manual',
    );
    expect(find.text('Salvar'), findsOneWidget);
  });

  testWidgets('Abre detalhes ao tocar cliente na lista', (
    WidgetTester tester,
  ) async {
    await _createClientAndOpenDetail(tester);

    expect(find.text('Identificação'), findsOneWidget);
    expect(find.text('Contato'), findsOneWidget);
    expect(find.byKey(const Key('client_edit_button')), findsOneWidget);
    expect(find.byKey(const Key('client_delete_button')), findsOneWidget);
    expect(find.text('529.982.247-25'), findsOneWidget);
  });

  testWidgets('Exibe observações internas somente nos detalhes', (
    WidgetTester tester,
  ) async {
    await _openNewClientForm(tester);
    await _fillRequiredFields(tester);
    await tester.enterText(
      find.byKey(const Key('client_notes_field')),
      'Observação secreta da equipe',
    );
    await _tapSave(tester);

    await tester.tap(find.text('Maria Silva').first);
    await tester.pumpAndSettle();

    expect(find.text('Observações internas'), findsOneWidget);
    expect(find.text('Observação secreta da equipe'), findsOneWidget);
  });

  testWidgets('Exibe feedback global após atualização', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_createTestApp());
    await tester.pumpAndSettle();

    ClientListFeedbackPresenter.showSnackBar(ClientListFeedback.updated);
    await tester.pump();

    expect(find.text('Cliente atualizado com sucesso'), findsOneWidget);
  });

  testWidgets('Edita cliente e retorna à lista com feedback', (
    WidgetTester tester,
  ) async {
    await _createClientAndOpenDetail(tester);

    await tester.tap(find.byKey(const Key('client_edit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Editar cliente'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('client_name_field')),
      'Maria Atualizada',
    );
    await tester.enterText(
      find.byKey(const Key('client_whatsapp_field')),
      '67981495959',
    );
    await _tapSave(tester);

    _expectClientsHeaderTitle();
    expect(find.text('Maria Atualizada'), findsWidgets);
  });

  testWidgets('Exclui cliente após confirmação com nome', (
    WidgetTester tester,
  ) async {
    await _createClientAndOpenDetail(tester);

    await tester.tap(find.byKey(const Key('client_delete_button')));
    await tester.pumpAndSettle();

    expect(find.text('Excluir cliente'), findsOneWidget);
    expect(
      find.textContaining('Deseja excluir "Maria Silva"?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.pump();

    expect(find.text('Nenhum cliente cadastrado'), findsOneWidget);
    expect(find.text('Maria Silva'), findsNothing);
  });
}
