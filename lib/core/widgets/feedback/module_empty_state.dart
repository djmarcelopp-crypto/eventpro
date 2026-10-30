import 'package:flutter/material.dart';

/// Estado vazio ÚNICO das telas de módulo do OPPER PRO.
///
/// A composição é a aprovada em Clientes, com o brilho reduzido:
///   * tile do ícone em superfície graphite com filete dourado fino;
///   * título curto em uma linha (a fonte encolhe, nunca quebra);
///   * mensagem de apoio em até três linhas, largura de leitura confortável;
///   * **um** CTA principal, largo o bastante para o dedo.
///
/// Antes cada módulo tinha o seu: Clientes com halo dourado, Catálogo com um
/// desenho de placeholder genérico, Orçamentos/Contratos com o `AppEmptyState`
/// padrão. Na mesma sessão de uso, a pessoa via quatro desenhos diferentes
/// para o mesmo momento (lista vazia).
class ModuleEmptyState extends StatelessWidget {
  const ModuleEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionKey,
  });

  final IconData icon;
  final String title;
  final String message;

  /// Quando nulos, nenhum CTA é desenhado (estado informativo, sem ação).
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  /// Dourado da identidade da Home — aqui só no filete, no glifo e na ação.
  static const Color gold = Color(0xFFF1BF61);

  /// Tinta sobre o dourado: o carvão quente da referência.
  static const Color _onGold = Color(0xFF201400);
  static const Color _supportInk = Color(0xFFB9B9B9);

  static const double _tileSize = 84;
  static const double _tileRadius = 23;
  static const double _glyphSize = 44;
  static const double _actionHeight = 54;
  static const double _actionRadius = 15;
  static const double _contentWidth = 340;

  @override
  Widget build(BuildContext context) {
    // Rola quando a altura útil não couber (fonte do sistema ampliada, por
    // exemplo) e senta um pouco acima do centro, como na referência.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Dentro de uma lista (altura infinita) não há centro para ocupar nem
        // rolagem própria: o bloco é apenas o seu tamanho natural. Sem esta
        // guarda, `minHeight` virava infinito e o layout estourava.
        final bounded = constraints.maxHeight.isFinite;
        final content = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _contentWidth),
            child: _body(),
          ),
        );

        if (!bounded) {
          return Center(child: content);
        }

        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 56).clamp(0.0, double.infinity),
            ),
            child: Center(child: content),
          ),
        );
      },
    );
  }

  Widget _body() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _GlyphTile(icon: icon),
        const SizedBox(height: 26),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: Text(
            title,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 21,
              fontWeight: FontWeight.w600,
              height: 1.2,
              letterSpacing: -0.2,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.55,
            color: _supportInk,
          ),
        ),
        const SizedBox(height: 26),
        if (actionLabel != null && onAction != null)
          SizedBox(
            width: double.infinity,
            height: _actionHeight,
            child: Material(
              color: gold,
              borderRadius: BorderRadius.circular(_actionRadius),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: actionKey,
                onTap: onAction,
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.add_circle_outline,
                        size: 21,
                        color: _onGold,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        actionLabel!,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                          color: _onGold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Tile do ícone: superfície graphite, filete dourado aceso no topo e um
/// único halo curto. O bloom largo da referência de Clientes saiu — era o
/// ponto mais luminoso das telas secundárias.
class _GlyphTile extends StatelessWidget {
  const _GlyphTile({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    const gold = ModuleEmptyState.gold;
    return Container(
      width: ModuleEmptyState._tileSize,
      height: ModuleEmptyState._tileSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ModuleEmptyState._tileRadius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF141310), Color(0xFF0B0A08)],
        ),
        border: Border.all(color: gold.withValues(alpha: 0.34)),
        boxShadow: [
          BoxShadow(
            color: gold.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          size: ModuleEmptyState._glyphSize,
          color: gold,
        ),
      ),
    );
  }
}
