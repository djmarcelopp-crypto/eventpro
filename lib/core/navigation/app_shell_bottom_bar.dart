import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_text_styles.dart';
import '../../app/router/app_router.dart';
import 'app_shell_destination.dart';
import 'app_shell_shortcuts.dart';

/// Destinos da barra inferior (iPhone, Android, iPad e tablets).
///
/// A barra é **personalizável**: "Visão Geral" é fixa (a casa, sempre no
/// primeiro item) e as quatro vagas seguintes são os atalhos escolhidos pelo
/// usuário — [appShellShortcutsProvider]. Não há DJ PRO AI fixo: o módulo
/// continua inteiro na gaveta (índice completo, quinze destinos) e na rota
/// `/assistant`.
///
/// Nenhum destino é inventado: as vagas só aceitam rotas que já existem em
/// [appShellDestinations].
///
/// A gaveta continua sendo o índice completo; a barra é o atalho primário, não
/// uma segunda navegação.
List<String> appShellBottomBarRoutesFor(List<String>? shortcuts) =>
    appShellBarRoutes(shortcuts);

/// Resolve o destino do shell para uma rota, sem duplicar a definição.
AppShellDestination appShellDestinationForRoute(String route) {
  return appShellDestinations.firstWhere(
    (destination) => destination.route == route,
    orElse: () => appShellDestinations.first,
  );
}

/// Índice do item ativo na barra inferior, ou `-1` quando a rota atual não é um
/// dos itens (ex.: Clientes fora dos atalhos). Nesse caso a barra permanece
/// visível — para o usuário sempre poder voltar — mas sem destaque falso.
int appShellBottomBarSelectedIndex(String location, {List<String>? shortcuts}) {
  final routes = appShellBottomBarRoutesFor(shortcuts);
  for (var index = 0; index < routes.length; index++) {
    final route = routes[index];
    if (location == route || location.startsWith('$route/')) {
      return index;
    }
  }
  return -1;
}

/// Rotas-raiz que, por decisão visual, NÃO mostram a barra inferior.
///
/// Hoje só o DJ PRO AI: a referência oficial é tela cheia (sem barra), com a
/// conversa ocupando toda a altura. A saída continua no `leading` do cabeçalho
/// do próprio módulo e o índice completo segue na gaveta.
const appShellHidesBottomBarRoutes = <String>[AppRoutes.assistant];

/// A barra só aparece em rotas-raiz de módulo.
///
/// Telas empilhadas (detalhes, formulários, pré-visualização de PDF) já têm o
/// próprio rodapé de ações: empilhar uma segunda barra nelas criaria navegação
/// duplicada e comeria altura útil.
///
/// O DJ PRO AI é a exceção entre as rotas-raiz: a referência oficial
/// (`DJ PRO AI_ Assistente Dourado Futurista-2.png`) é tela cheia, sem barra —
/// a conversa ocupa a altura inteira e o retorno é o `leading` do próprio
/// cabeçalho.
///
/// A orientação é decidida por quem chama: a prancha master é composta de telas
/// em RETRATO (proporção 0,488), e é esse o padrão de navegação que ela define.
bool appShellShowsBottomBar(String location) {
  if (appShellHidesBottomBarRoutes.contains(location)) return false;
  return appShellDestinations.any(
    (destination) => destination.route == location,
  );
}

/// Barra de navegação inferior do shell.
///
/// Reproduz a barra da prancha de referência: superfície preta com um fio
/// dourado no topo, item ativo em **dourado** (ícone e rótulo) e os demais em
/// cinza. Não há pílula de fundo: o destaque é a cor, como na referência.
///
/// Tipografia e alvos de toque são dimensionados para leitura confortável a
/// 45+: rótulo de 11,5 px (nunca truncado) e ícone de 22 px.
class AppShellBottomBar extends ConsumerWidget {
  const AppShellBottomBar({super.key, required this.location});

  final String location;

  /// Altura do conteúdo, sem a área segura inferior.
  ///
  /// Medida na prancha (Painel premium de eventos OPPERPRO): 8 px de folga
  /// acima do ícone, ícone de 22, ~7 até o rótulo e o rótulo de 11 — o par
  /// centralizado em 66 px. A folga mantém o rótulo "Orçamentos" (o mais largo)
  /// em uma linha só.
  static const double contentHeight = 66;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Enquanto o arquivo é lido, a barra usa o padrão — nenhum item pisca.
    final shortcuts =
        ref.watch(appShellShortcutsProvider).value ??
        defaultAppShellShortcutRoutes;
    final routes = appShellBottomBarRoutesFor(shortcuts);
    final selectedIndex = appShellBottomBarSelectedIndex(
      location,
      shortcuts: shortcuts,
    );

    return Column(
      key: const Key('app_shell_bottom_bar'),
      mainAxisSize: MainAxisSize.min,
      children: [
        // Prancha: a barra é preta pura, fechada por um fio dourado de 1 px
        // que acende no centro e apaga nas pontas — o traço não atravessa a
        // tela com a mesma luz de ponta a ponta.
        Container(
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.0),
                AppColors.primary.withValues(alpha: 0.62),
                AppColors.primary.withValues(alpha: 0.62),
                AppColors.primary.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.06, 0.94, 1.0],
            ),
          ),
        ),
        ColoredBox(
          color: Colors.black,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: contentHeight,
              child: Row(
                children: [
                  for (var index = 0; index < routes.length; index++)
                    Expanded(
                      child: _AppShellBottomBarItem(
                        destination: appShellDestinationForRoute(routes[index]),
                        selected: index == selectedIndex,
                        onTap: () => context.go(routes[index]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AppShellBottomBarItem extends StatelessWidget {
  const _AppShellBottomBarItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppShellDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Referência: o item ativo é DOURADO (ícone e rótulo) e os demais ficam em
    // cinza claro. Não existe pílula atrás do ícone.
    final color = selected
        ? AppColors.primary
        : AppColors.white.withValues(alpha: 0.55);

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        // O realce já é dado pela cor; o splash aqui viraria ruído visual.
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(destination.glyph, color: color, size: 22),
            const SizedBox(height: 6),
            // O rótulo nunca quebra: cinco itens dividem a largura do aparelho,
            // e um nome de duas linhas desalinharia a barra inteira. `scaleDown`
            // mantém o texto completo legível em vez de truncar.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: SizedBox(
                height: 14,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11,
                      height: 1.15,
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
