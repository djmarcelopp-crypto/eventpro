import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'models/proposal_template.dart';

/// Defines the event that fires when the user confirms the chosen proposal
/// model by tapping the continuation button.
typedef ProposalTemplateChosen = void Function(ProposalTemplate template);

/// A premium decision screen that lets the user pick a strategic proposal
/// model for a commercial quote.
///
/// Design philosophy (held as an explicit contract for this screen):
/// less effects, more typography; less decoration, more hierarchy; less
/// glow, more sophistication. The interface should convey that the user is
/// choosing a commercial strategy, not a PDF layout.
///
/// When injected with an [initial] selection it starts pre-selected,
/// otherwise it preselects the recommended model.
class PickProposalTemplateScreen extends StatefulWidget {
  const PickProposalTemplateScreen({
    super.key,
    this.initial,
    this.onContinue,
  });

  /// Optional starting selection. When null, the recommended model is used.
  final ProposalTemplate? initial;

  /// Optional callback invoked with the selected model when the user presses
  /// CONTINUE. When null the screen still resolves the selection locally.
  final ProposalTemplateChosen? onContinue;

  @override
  State<PickProposalTemplateScreen> createState() =>
      _PickProposalTemplateScreenState();
}

class _PickProposalTemplateScreenState
    extends State<PickProposalTemplateScreen> {
  static const Color _officialBlue = Color(0xFF00A8E8);

  late ProposalTemplate _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial ??
        (ProposalTemplate.values.firstWhere(
          (template) => template.recommended,
          orElse: () => ProposalTemplate.essential,
        ));
  }

  void _select(ProposalTemplate template) {
    if (template == _selected) return;
    setState(() => _selected = template);
  }

  void _handleContinue() {
    widget.onContinue?.call(_selected);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('proposal_template_screen'),
      backgroundColor: AppColors.background,
      appBar: AppBar(
        key: const Key('proposal_template_appbar'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Voltar',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Tipo de Proposta',
          style: AppTextStyles.titleMedium.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    _buildHeader(),
                    const SizedBox(height: 28),
                    _buildCards(),
                    const SizedBox(height: 30),
                    _buildSummary(),
                    const SizedBox(height: 22),
                    _buildContinueButton(),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Qual modelo de proposta?',
          style: AppTextStyles.displayLarge.copyWith(
            fontSize: 26,
            height: 1.15,
            letterSpacing: 0.4,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'A IA recomenda automaticamente o melhor modelo para cada cliente.',
          style: AppTextStyles.bodyLarge.copyWith(
            fontSize: 15,
            color: AppColors.secondaryText,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildCards() {
    return Column(
      children: [
        for (final template in ProposalTemplate.values) ...[
          _buildCard(template),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  Widget _buildCard(ProposalTemplate template) {
    final selected = template == _selected;
    final recommended = template.recommended;

    final borderColor =
        selected ? _officialBlue : AppColors.border;
    final borderStroke = selected ? 1.4 : 1.0;
    final background = selected
        ? const Color(0xFF181C26)
        : AppColors.surface;

    return Material(
      key: Key('proposal_template_card_${template.name}'),
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _select(template),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: borderStroke),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            template.name,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        if (recommended) ...[
                          const SizedBox(width: 10),
                          _buildRecommendedBadge(selected),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      template.pages,
                      style: AppTextStyles.labelLarge.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _officialBlue,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      template.description,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontSize: 14,
                        color: AppColors.secondaryText,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              _buildSelectionIndicator(selected),
            ],
          ),
        ),
      ),
    );
  }

  /// Thin, discreet "etiquette" for the recommended model. No heavy weight.
  Widget _buildRecommendedBadge(bool selected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF242A38),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF303A4D), width: 0.7),
      ),
      child: Text(
        'RECOMENDADO',
        style: TextStyle(
          color: selected ? _officialBlue : AppColors.secondaryText,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          height: 1,
        ),
      ),
    );
  }

  /// Small, quiet check. Elegant, no glow, no oversized circle.
  Widget _buildSelectionIndicator(bool selected) {
    if (!selected) {
      return Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF3A3A3A), width: 1.2),
        ),
        child: const SizedBox.shrink(),
      );
    }

    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _officialBlue,
      ),
      child: const Icon(
        Icons.check_rounded,
        size: 14,
        color: AppColors.white,
      ),
    );
  }

  Widget _buildSummary() {
    final pages = _selected.pages;
    final readingLabel = _selected.readingLabel;

    final meta = readingLabel != null
        ? '$pages • $readingLabel'
        : pages;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFF171A20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF23262D)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Proposta selecionada',
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    color: AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _selected.name,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  meta,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontSize: 13,
                    color: _officialBlue,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 18,
            color: AppColors.secondaryText,
          ),
        ],
      ),
    );
  }

  Widget _buildContinueButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('proposal_template_continue_button'),
          onTap: _handleContinue,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF24262B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF2F3137), width: 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'CONTINUAR',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: _officialBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
