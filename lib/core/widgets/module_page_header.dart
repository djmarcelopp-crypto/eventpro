import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../../app/router/app_router.dart';

/// Cabeçalho ÚNICO das telas secundárias (módulos) do OPPER PRO.
///
/// FONTE DE VERDADE: `Tela Premium de Clientes` (430 pt), aprovada pelo PO e
/// aplicada às seis telas-raiz de módulo — Clientes, Catálogo, Orçamentos,
/// Contratos, Agenda e Financeiro.
///
/// Composição medida na referência:
/// * seta de voltar em caixa quadrada de **50** com filete dourado, em x = 20;
/// * identificador do módulo em dourado, caixa alta, 11 com entreletra 1,9;
/// * título **completo**, 32 semibold, branco — sem contagem, sem reticências;
/// * **nenhuma** repetição de `OPPER PRO` dentro da tela;
/// * ação primária opcional ("+ Novo …") como pílula de contorno dourado.
///
/// Regra de produto desta casa: a contagem de registros NÃO vive no título.
/// Ela continua nos cabeçalhos de seção e nos rodapés de paginação, que é onde
/// o usuário lê o total junto da lista.
class ModulePageHeader extends StatelessWidget implements PreferredSizeWidget {
  const ModulePageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.backButtonKey,
    this.onBack,
    this.actionLabel,
    this.onAction,
    this.actionKey,
    this.leadingActions = const [],
  });

  /// Identificador curto do módulo ("COMERCIAL", "FINANCEIRO", "AGENDA").
  final String eyebrow;

  /// Título completo da tela ("Clientes", "Catálogo", "Orçamentos").
  final String title;

  /// Chave da seta de voltar — cada módulo mantém a sua, porque os testes e a
  /// homologação já apontam para elas.
  final Key backButtonKey;

  /// Retorno. Sem callback, o cabeçalho faz o que todos faziam: volta na pilha
  /// quando é possível, senão vai para a Visão Geral.
  final VoidCallback? onBack;

  /// Ação primária do topo. Quando nula, nenhuma pílula é desenhada (é o caso
  /// da lista vazia, em que o CTA vive no estado vazio).
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  /// Ações extras à direita (ícones próprios do módulo), antes da pílula.
  final List<Widget> leadingActions;

  /// Dourado da identidade da Home (#F1BF61).
  static const Color gold = Color(0xFFF1BF61);
  static const Color _arrowInk = Color(0xFFEFE4C6);

  static const double _backBox = 50;
  static const double _backRadius = 14;

  /// Altura medida na referência (caixa de 50 + respiro dentro da área segura).
  static const double toolbarHeight = 84;

  @override
  Size get preferredSize =>
      const Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: toolbarHeight,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 0,
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.white,
      elevation: 0,
      title: SizedBox(
        height: toolbarHeight,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _BackBox(
                key: backButtonKey,
                gold: gold,
                ink: _arrowInk,
                size: _backBox,
                radius: _backRadius,
                onTap: () {
                  final callback = onBack;
                  if (callback != null) {
                    callback();
                    return;
                  }
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.dashboard);
                  }
                },
              ),
              const SizedBox(width: 20),
              Expanded(
                // A coluna de texto senta alguns pontos abaixo do centro da
                // seta, como na referência.
                child: Align(
                  alignment: const Alignment(-1, 0.82),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.9,
                          height: 1.1,
                          color: gold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Título COMPLETO: nunca trunca. Em largura extrema a
                      // fonte reduz o mínimo necessário.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 32,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.6,
                            height: 1.08,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (final action in leadingActions) ...[
                const SizedBox(width: 6),
                action,
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(width: 12),
                _HeaderAction(
                  actionKey: actionKey,
                  label: actionLabel!,
                  onPressed: onAction!,
                  gold: gold,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Seta de voltar na caixa de filete dourado da referência.
class _BackBox extends StatelessWidget {
  const _BackBox({
    super.key,
    required this.gold,
    required this.ink,
    required this.size,
    required this.radius,
    required this.onTap,
  });

  final Color gold;
  final Color ink;
  final double size;
  final double radius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Voltar',
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            splashColor: gold.withValues(alpha: 0.08),
            highlightColor: gold.withValues(alpha: 0.05),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: gold.withValues(alpha: 0.42)),
              ),
              child: Center(
                child: Icon(Icons.arrow_back_rounded, size: 21, color: ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ação primária do topo — pílula dourada de contorno, discreta.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.actionKey,
    required this.label,
    required this.onPressed,
    required this.gold,
  });

  final Key? actionKey;
  final String label;
  final VoidCallback onPressed;
  final Color gold;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: actionKey,
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: gold.withValues(alpha: 0.55)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 16, color: gold),
              const SizedBox(width: 6),
              // Rótulo curto no topo ("Novo cliente", "Novo orçamento"): se a
              // tela for estreita, encolhe em vez de empurrar o título.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: gold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
