import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_date_field.dart';
import '../../../core/widgets/app_text_field.dart';

class QuoteEventSection extends StatelessWidget {
  const QuoteEventSection({
    super.key,
    required this.nameController,
    required this.typeController,
    required this.honoreeNameController,
    required this.eventDate,
    required this.eventDateFirstDate,
    required this.eventDateLastDate,
    required this.eventDateInitialPickerDate,
    required this.startTimeController,
    required this.endTimeController,
    required this.venueNameController,
    required this.addressController,
    required this.guestCountController,
    required this.guestCountError,
    required this.onEventDateChanged,
    required this.onPickStartTime,
    required this.onClearStartTime,
    required this.onPickEndTime,
    required this.onClearEndTime,
    required this.onGuestCountChanged,
    this.revisionMode = false,
  });

  final TextEditingController nameController;
  final TextEditingController typeController;

  /// Nome do homenageado do evento (aniversariante, debutante, formando…).
  /// Campo genérico de propósito: a seção continua sendo "Dados do evento".
  final TextEditingController honoreeNameController;

  final DateTime? eventDate;
  final DateTime eventDateFirstDate;
  final DateTime eventDateLastDate;
  final DateTime eventDateInitialPickerDate;
  final TextEditingController startTimeController;
  final TextEditingController endTimeController;
  final TextEditingController venueNameController;
  final TextEditingController addressController;
  final TextEditingController guestCountController;
  final String? guestCountError;
  final ValueChanged<DateTime?> onEventDateChanged;
  final VoidCallback onPickStartTime;
  final VoidCallback onClearStartTime;
  final VoidCallback onPickEndTime;
  final VoidCallback onClearEndTime;
  final ValueChanged<String> onGuestCountChanged;

  /// Modo revisão de orçamento aprovado: campos cadastrais do evento continuam
  /// editáveis, mas data e horário ficam travados (regra do CP-D1 — alterar
  /// data/horário mexe em agenda, equipe e equipamentos, não é correção
  /// cadastral).
  final bool revisionMode;

  static const revisionLockedHint =
      'Data e horário permanecem bloqueados após a aprovação.';

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const Key('quote_event_section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Dados do evento', style: AppTextStyles.titleMedium),
          const SizedBox(height: 4),
          Text(
            revisionMode
                ? 'Revisão — somente dados cadastrais'
                : 'Opcional',
            key: revisionMode
                ? const Key('quote_event_revision_hint')
                : null,
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_event_name_field'),
            label: 'Nome do evento',
            controller: nameController,
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_event_type_field'),
            label: 'Tipo do evento',
            controller: typeController,
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_event_honoree_field'),
            label: 'Nome do aniversariante / homenageado',
            controller: honoreeNameController,
          ),
          const SizedBox(height: 16),
          AppDateField(
            fieldKey: const Key('quote_event_date_field'),
            label: 'Data do evento',
            hint: 'DD/MM/AAAA',
            value: eventDate,
            onChanged: onEventDateChanged,
            firstDate: eventDateFirstDate,
            lastDate: eventDateLastDate,
            initialPickerDate: eventDateInitialPickerDate,
            enabled: !revisionMode,
          ),
          if (revisionMode) ...[
            const SizedBox(height: 4),
            Text(
              revisionLockedHint,
              key: const Key('quote_event_date_locked_hint'),
              style: AppTextStyles.caption,
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _PickerField(
                  key: const Key('quote_event_start_time_field'),
                  label: 'Horário inicial',
                  controller: startTimeController,
                  onTap: onPickStartTime,
                  enabled: !revisionMode,
                  onClear: revisionMode || startTimeController.text.isEmpty
                      ? null
                      : onClearStartTime,
                  icon: Icons.access_time,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _PickerField(
                  key: const Key('quote_event_end_time_field'),
                  label: 'Horário final',
                  controller: endTimeController,
                  onTap: onPickEndTime,
                  enabled: !revisionMode,
                  onClear: revisionMode || endTimeController.text.isEmpty
                      ? null
                      : onClearEndTime,
                  icon: Icons.access_time,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_event_venue_field'),
            label: 'Nome do local',
            controller: venueNameController,
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_event_address_field'),
            label: 'Endereço do evento',
            controller: addressController,
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('quote_event_guest_count_field'),
            label: 'Quantidade de convidados',
            controller: guestCountController,
            keyboardType: TextInputType.number,
            onChanged: onGuestCountChanged,
          ),
          if (guestCountError != null) ...[
            const SizedBox(height: 4),
            Text(
              guestCountError!,
              style: AppTextStyles.caption.copyWith(color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    super.key,
    required this.label,
    required this.controller,
    required this.onTap,
    this.onClear,
    this.icon = Icons.calendar_today_outlined,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: label,
      controller: controller,
      readOnly: true,
      enabled: enabled,
      onTap: onTap,
      suffixIcon: onClear == null
          ? Icon(icon, size: 20)
          : IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: onClear,
            ),
    );
  }
}
