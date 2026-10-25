import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_text_styles.dart';
import 'app_shell_destination.dart';

/// Persistent desktop/mobile navigation shell for the product experience.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  static const _railBreakpoint = 900.0;

  static VoidCallback? menuActionOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_AppShellMenuScope>()
        ?.onMenuPressed;
  }

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _railVisible = true;

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final selectedIndex = appShellSelectedIndex(location);
    // A Agenda (MASTER REFERENCE) ocupa a largura total: sem menu lateral,
    // para ganhar área horizontal. A Visão Geral mantém o menu original.
    final fullBleed = appShellUsesFullBleed(location);

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= AppShell._railBreakpoint;
        // Composições full-bleed (Agenda) não exibem o menu lateral. Em telas
        // largas elas usam o mesmo scaffold com DRAWER do layout compacto, para
        // que o controle de menu do cabeçalho continue abrindo a navegação
        // existente — sem redesenhar o menu.
        if (useRail && !fullBleed) {
          return Scaffold(
            body: Row(
              children: [
                if (_railVisible) ...[
                  NavigationRail(
                    key: const Key('app_shell_rail'),
                    backgroundColor: AppColors.surface,
                    indicatorColor: AppColors.primary,
                    selectedIndex: selectedIndex,
                    scrollable: true,
                    onDestinationSelected: (index) {
                      context.go(appShellDestinations[index].route);
                    },
                    labelType: NavigationRailLabelType.all,
                    selectedIconTheme: const IconThemeData(
                      color: AppColors.background,
                    ),
                    selectedLabelTextStyle: AppTextStyles.caption.copyWith(
                      color: AppColors.background,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedIconTheme: IconThemeData(
                      color: AppColors.white.withValues(alpha: 0.7),
                    ),
                    unselectedLabelTextStyle: AppTextStyles.caption.copyWith(
                      color: AppColors.white.withValues(alpha: 0.7),
                    ),
                    destinations: [
                      for (
                        var index = 0;
                        index < appShellDestinations.length;
                        index++
                      )
                        NavigationRailDestination(
                          icon: AppIcon(
                            appShellDestinations[index].glyph,
                            color: index == selectedIndex
                                ? AppColors.background
                                : AppColors.white.withValues(alpha: 0.7),
                          ),
                          label: Text(appShellDestinations[index].label),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1, color: AppColors.border),
                ],
                Expanded(
                  child: _AppShellMenuScope(
                    onMenuPressed: () {
                      setState(() => _railVisible = !_railVisible);
                    },
                    child: widget.child,
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          key: _scaffoldKey,
          drawer: Drawer(
            key: const Key('app_shell_drawer'),
            backgroundColor: AppColors.surface,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Text(
                      'OPPER PRO',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  for (
                    var index = 0;
                    index < appShellDestinations.length;
                    index++
                  )
                    ListTile(
                      leading: AppIcon(
                        appShellDestinations[index].glyph,
                        color: index == selectedIndex
                            ? AppColors.primary
                            : AppColors.white.withValues(alpha: 0.75),
                        size: 24,
                      ),
                      title: Text(
                        appShellDestinations[index].label,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: index == selectedIndex
                              ? AppColors.primary
                              : AppColors.white,
                        ),
                      ),
                      selected: index == selectedIndex,
                      onTap: () {
                        Navigator.of(context).pop();
                        context.go(appShellDestinations[index].route);
                      },
                    ),
                ],
              ),
            ),
          ),
          body: KeyedSubtree(
            key: const Key('app_shell_scaffold'),
            child: _AppShellMenuScope(
              onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
              child: widget.child,
            ),
          ),
        );
      },
    );
  }
}

class _AppShellMenuScope extends InheritedWidget {
  const _AppShellMenuScope({required this.onMenuPressed, required super.child});

  final VoidCallback onMenuPressed;

  @override
  bool updateShouldNotify(_AppShellMenuScope oldWidget) {
    return onMenuPressed != oldWidget.onMenuPressed;
  }
}
