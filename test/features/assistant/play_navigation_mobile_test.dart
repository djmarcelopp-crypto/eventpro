import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/navigation/app_shell.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// FASE 1/2 — saída de navegação do DJ PRO AI.
///
/// Garante que a tela NÃO prende o usuário:
///   • montada sob o shell (produção), o controle inicial abre o menu;
///   • quando há pilha, o controle inicial volta (pop real);
///   • o composer respeita a área segura inferior e o teclado.

const _iphone = Size(430, 932);

AssistantCapabilities _productionCaps() =>
    AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
      canPlayDiagnosticSurfaces: false,
    );

GoRouter _router({required bool pushDetail}) {
  return GoRouter(
    initialLocation: AppRoutes.assistant,
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            builder: (_, _) => const Scaffold(body: Text('DASHBOARD')),
          ),
          GoRoute(
            path: AppRoutes.assistant,
            builder: (_, _) => PlayPage(capabilities: _productionCaps()),
          ),
        ],
      ),
    ],
  );
}

Future<GoRouter> _pump(WidgetTester tester, {Size size = _iphone}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = _router(pushDetail: false);
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(child: MaterialApp.router(routerConfig: router)),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  group('DJ PRO AI — saída de navegação', () {
    testWidgets('rota de topo: oferece voltar para a Visão Geral', (
      tester,
    ) async {
      await _pump(tester);

      // Antes da correção o AppBar não tinha `leading` nenhum: no celular a
      // tela não oferecia saída. Agora o cabeçalho da referência traz o botão
      // circular com o chevron fino.
      expect(find.byTooltip('Voltar'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD'), findsOneWidget);
      expect(find.byType(PlayPage), findsNothing);
    });

    testWidgets('com pilha: o voltar faz pop real, não go()', (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.dashboard,
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (_, _) => const Scaffold(body: Text('DASHBOARD')),
              ),
              GoRoute(
                path: AppRoutes.assistant,
                builder: (_, _) => PlayPage(capabilities: _productionCaps()),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      tester.view.physicalSize = _iphone;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();

      router.push(AppRoutes.assistant);
      await tester.pumpAndSettle();
      expect(find.byType(PlayPage), findsOneWidget);
      expect(router.canPop(), isTrue);

      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD'), findsOneWidget);
    });
  });

  group('DJ PRO AI — composição mobile', () {
    testWidgets('campo de digitação respeita a área segura inferior', (
      tester,
    ) async {
      tester.view.physicalSize = _iphone;
      tester.view.devicePixelRatio = 1.0;
      // iPhone com home indicator.
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.reset);

      final router = _router(pushDetail: false);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();

      final field = tester.getRect(find.byType(TextField));
      final screenH = 932.0;
      final bottomInset = 34.0;

      // ignore: avoid_print
      print('SAFE campo_bottom=${field.bottom.toStringAsFixed(0)} '
          'limite_seguro=${(screenH - bottomInset).toStringAsFixed(0)}');

      expect(
        field.bottom,
        lessThanOrEqualTo(screenH - bottomInset),
        reason: 'o campo não pode ficar sob o home indicator',
      );
    });

    testWidgets('teclado aberto: campo visível e sem overflow', (tester) async {
      tester.view.physicalSize = _iphone;
      tester.view.devicePixelRatio = 1.0;
      // Teclado de ~336 px ocupando a base.
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      addTearDown(tester.view.reset);

      final router = _router(pushDetail: false);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();

      final field = tester.getRect(find.byType(TextField));
      // ignore: avoid_print
      print('TECLADO campo_bottom=${field.bottom.toStringAsFixed(0)} '
          'teclado_topo=${(932 - 336).toStringAsFixed(0)}');

      // A área de digitação fica acima do teclado.
      expect(field.bottom, lessThanOrEqualTo(932 - 336));
      // E não há exceção de layout (overflow) com o teclado aberto.
      expect(tester.takeException(), isNull);
    });
  });
}
