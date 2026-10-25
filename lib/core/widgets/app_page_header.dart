import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../navigation/app_shell.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Controle inicial padrão de uma tela de módulo.
///
/// Regras (as mesmas aplicadas desde sempre pelo [AppPageHeader]):
///   • se há pilha, mostra "Voltar" (pop real);
///   • se não há pilha e a rota não é raiz, mostra "Voltar" que leva à Visão
///     Geral (navegação por `go()`);
///   • na raiz, mostra o "Menu" do shell.
///
/// Extraído para ser reusado por telas que precisam de um `AppBar` próprio
/// (como o DJ PRO AI, que tem título em duas linhas) e ficariam sem qualquer
/// saída de navegação se montassem um `AppBar` sem `leading` — o que prendia
/// o usuário na tela no celular.
class AppPageLeading extends StatelessWidget {
  const AppPageLeading({super.key, this.forceBack = false, this.onBack});

  final bool forceBack;
  final VoidCallback? onBack;

  static bool _isOperationsRoot(String location) {
    return location == AppRoutes.dashboard ||
        location == AppRoutes.splash ||
        location == '/';
  }

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    final location = router == null
        ? AppRoutes.dashboard
        : GoRouterState.of(context).uri.path;
    final stackCanPop = router != null && context.canPop();
    final canPop = forceBack || stackCanPop;
    final showBackToDashboard =
        router != null && !canPop && !_isOperationsRoot(location);

    if (canPop || showBackToDashboard) {
      return IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Voltar',
        onPressed:
            onBack ??
            () {
              // Prefer a real stack pop; dashboard is only a no-stack fallback.
              if (router != null && context.canPop()) {
                context.pop();
                return;
              }
              if (router != null) {
                context.go(AppRoutes.dashboard);
              }
            },
      );
    }

    return IconButton(
      key: const Key('app_page_menu_button'),
      icon: const Icon(Icons.menu),
      tooltip: 'Menu',
      onPressed: () {
        final shellAction = AppShell.menuActionOf(context);
        if (shellAction != null) {
          shellAction();
          return;
        }
        Scaffold.maybeOf(context)?.openDrawer();
      },
    );
  }
}

/// Standardized app bar for module screens.
///
/// Prefer stack pop when available. For shallow `go()` module switches, show
/// back to the operations dashboard. On the dashboard itself, show the shell
/// menu affordance for compact layouts.
class AppPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    this.actions,
    this.forceBack = false,
    this.onBack,
    this.bottom,
    this.centerTitle = false,
  });

  final String title;
  final List<Widget>? actions;
  final bool forceBack;
  final VoidCallback? onBack;
  final PreferredSizeWidget? bottom;

  /// Centraliza o título entre o controle inicial e as ações.
  ///
  /// Usado pela Visão Geral, cuja composição aprovada tem o título centralizado.
  final bool centerTitle;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: AppPageLeading(forceBack: forceBack, onBack: onBack),
      automaticallyImplyLeading: false,
      centerTitle: centerTitle,
      title: Text(
        title,
        style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
      ),
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.white,
      elevation: 0,
      actions: actions,
      bottom: bottom,
    );
  }
}
