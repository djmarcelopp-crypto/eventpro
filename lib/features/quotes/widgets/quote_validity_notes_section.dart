import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_date_field.dart';
import '../../../core/widgets/app_text_field.dart';

class QuoteValidityNotesSection extends StatelessWidget {
  const QuoteValidityNotesSection({
    super.key,
    required this.validUntil,
    required this.validUntilError,
    required this.validUntilFirstDate,
    required this.validUntilLastDate,
    required this.validUntilInitialPickerDate,
    required this.notesController,
    required this.internalNotesController,
    required this.guaranteesController,
    required this.onValidUntilChanged,
  });

  final DateTime? validUntil;
  final String? validUntilError;
  final DateTime validUntilFirstDate;
  final DateTime validUntilLastDate;
  final DateTime validUntilInitialPickerDate;
  final TextEditingController notesController;
  final TextEditingController internalNotesController;

  /// Garantias apresentadas ao cliente no PDF (v34). Texto livre por
  /// orçamento; vazio mantém os cards padrão do PDF.
  final TextEditingController guaranteesController;

  final ValueChanged<DateTime?> onValidUntilChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const Key('quote_validity_notes_section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Validade e observações', style: AppTextStyles.titleMedium),
          const SizedBox(height: 16),
          AppDateField(
            fieldKey: const Key('quote_valid_until_field'),
            label: 'Validade do orçamento',
            hint: 'DD/MM/AAAA',
            value: validUntil,
            onChanged: onValidUntilChanged,
            firstDate: validUntilFirstDate,
            lastDate: validUntilLastDate,
            initialPickerDate: validUntilInitialPickerDate,
          ),
          if (validUntilError != null) ...[
            const SizedBox(height: 4),
            Text(
              validUntilError!,
              style: AppTextStyles.caption.copyWith(color: AppColors.error),
            ),
          ],
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_notes_field'),
            label: 'Observações para o cliente',
            controller: notesController,
            maxLines: 3,
            hint: 'Poderão aparecer no PDF futuro',
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_guarantees_field'),
            label: 'Garantias',
            controller: guaranteesController,
            maxLines: 4,
            hint: 'Uma garantia por linha — aparece na seção "Garantias" do PDF',
          ),
          const SizedBox(height: 8),
          Text(
            'Se ficar vazio, o PDF mostra as garantias padrão.',
            key: const Key('quote_guarantees_hint'),
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_internal_notes_field'),
            label: 'Observações internas',
            controller: internalNotesController,
            maxLines: 3,
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 16,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Esta informação não aparece no PDF, contrato ou materiais '
                  'compartilhados com o cliente.',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.warning,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
