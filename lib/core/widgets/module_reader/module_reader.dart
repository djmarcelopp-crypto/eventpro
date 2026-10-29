import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// PADRÃO DE NAVEGAÇÃO DOS MÓDULOS — camada de leitura.
///
/// Regra única, aplicada a Clientes, Catálogo, Orçamentos, Contratos,
/// Financeiro e Agenda:
///
/// * **VERTICAL (retrato)** — a lista continua sendo a experiência principal e
///   mostra apenas o essencial. O toque abre a ficha completa (as telas de
///   detalhe que já existem).
/// * **HORIZONTAL (paisagem)** — a MESMA lista encolhe para a coluna da
///   esquerda e o item selecionado ganha um painel ampliado à direita, com
///   mais informação (tabelas de valores, datas, histórico, ações).
///
/// O painel ampliado não substitui nada: é uma camada adicional de leitura. A
/// orientação retrato nunca é afetada — [ModuleReaderLayout] devolve a lista
/// exatamente como ela é hoje.
class ModuleReaderLayout extends StatelessWidget {
  const ModuleReaderLayout({
    super.key,
    required this.list,
    required this.detail,
    required this.placeholder,
    this.listWidth = 400,
  });

  /// Abaixo desta largura o módulo permanece em coluna única (retrato).
  static const double breakpoint = 820;

  /// Largura da coluna de lista na leitura ampliada.
  final double listWidth;

  /// A lista do módulo, sem nenhuma alteração de comportamento.
  final Widget list;

  /// Painel ampliado do item selecionado (null = nada selecionado).
  final Widget? detail;

  /// Estado vazio do painel ("selecione um item").
  final Widget placeholder;

  /// `true` quando a leitura ampliada deve estar ativa.
  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= breakpoint;

  @override
  Widget build(BuildContext context) {
    if (!isWide(context)) {
      return list;
    }

    return Row(
      key: const Key('module_reader_split'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: listWidth, child: list),
        Container(width: 1, color: AppColors.border),
        Expanded(
          child: detail == null
              ? placeholder
              : KeyedSubtree(
                  key: const Key('module_reader_detail'),
                  child: detail!,
                ),
        ),
      ],
    );
  }
}

/// Moldura do painel ampliado: cabeçalho com identidade do item, corpo
/// rolável e rodapé de ações. Só dados reais entram aqui.
class ModuleReaderPanel extends StatelessWidget {
  const ModuleReaderPanel({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.badge,
    required this.sections,
    this.actions = const [],
  });

  /// Linha curta acima do título (tipo do registro, número, status textual).
  final String eyebrow;
  final String title;
  final String? subtitle;

  /// Etiqueta de estado (ex.: "Aprovado", "Ativo").
  final ModuleReaderBadge? badge;

  /// Blocos de informação, na ordem em que aparecem.
  final List<Widget> sections;

  /// Ações reais do módulo (abrir ficha, WhatsApp, etc.).
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const Key('module_reader_panel'),
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            eyebrow.toUpperCase(),
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.headlineMedium,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 16),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: badge,
                ),
              ],
            ],
          ),
          if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
          for (final section in sections) ...[
            const SizedBox(height: 26),
            section,
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 30),
            Wrap(spacing: 12, runSpacing: 12, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Estado vazio da coluna ampliada.
class ModuleReaderPlaceholder extends StatelessWidget {
  const ModuleReaderPlaceholder({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('module_reader_placeholder'),
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chrome_reader_mode_outlined,
              size: 34,
              color: AppColors.primary.withValues(alpha: 0.65),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Selecione um item na lista ao lado.',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Etiqueta de estado do painel ampliado.
class ModuleReaderBadge extends StatelessWidget {
  const ModuleReaderBadge({
    super.key,
    required this.label,
    this.color = AppColors.primary,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Bloco com título e conteúdo do painel ampliado.
class ModuleReaderSection extends StatelessWidget {
  const ModuleReaderSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title.toUpperCase(),
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: child,
        ),
      ],
    );
  }
}

/// Linha rótulo/valor do painel ampliado.
class ModuleReaderRow extends StatelessWidget {
  const ModuleReaderRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                color: emphasize ? AppColors.primary : AppColors.white,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Par de indicadores numéricos (tabela simples de duas colunas).
class ModuleReaderStatGrid extends StatelessWidget {
  const ModuleReaderStatGrid({super.key, required this.stats});

  final List<ModuleReaderStat> stats;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [for (final stat in stats) stat],
    );
  }
}

class ModuleReaderStat extends StatelessWidget {
  const ModuleReaderStat({
    super.key,
    required this.label,
    required this.value,
    this.emphasis = false,
  });

  final String label;
  final String value;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 132),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
              fontSize: 10,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleSmall.copyWith(
              color: emphasis ? AppColors.primary : AppColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Botão de ação do painel ampliado (aparência dourada ou discreta).
class ModuleReaderAction extends StatelessWidget {
  const ModuleReaderAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final style = primary
        ? FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.background,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: AppColors.white,
            side: const BorderSide(color: AppColors.border),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          );

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 8)],
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );

    return primary
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }
}
