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
    this.eventEndDate,
    this.eventEndDateError,
    this.onEventEndDateChanged,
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
    this.dayTimesSection,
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

  /// Data final do evento (v34). `null` = evento de um único dia — o estado
  /// padrão e o de todo orçamento anterior à v34.
  final DateTime? eventEndDate;

  /// Erro da data final (ex.: anterior à inicial). `null` quando válida.
  final String? eventEndDateError;

  final ValueChanged<DateTime?>? onEventEndDateChanged;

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

  /// Editor da forma temporal dos dias (v36). `null` em evento de um dia — e
  /// nesse caso nada é renderizado, porque o contínuo e o por-dia produzem o
  /// mesmo intervalo. Recebido como widget pronto para que esta seção continue
  /// sendo só layout, sem carregar o estado da edição por dia.
  final Widget? dayTimesSection;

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
          // Data final (v34). Opcional e vazia por padrão: um evento de um
          // único dia continua sendo representado apenas pela data inicial.
          // Fica desabilitada enquanto não houver data inicial — não existe
          // faixa sem início.
          AppDateField(
            fieldKey: const Key('quote_event_end_date_field'),
            label: 'Data final do evento',
            hint: 'DD/MM/AAAA',
            value: eventEndDate,
            onChanged: onEventEndDateChanged ?? (_) {},
            firstDate: eventDate ?? eventDateFirstDate,
            lastDate: eventDateLastDate,
            initialPickerDate: eventDate ?? eventDateInitialPickerDate,
            enabled: !revisionMode && eventDate != null,
          ),
          if (eventEndDateError != null) ...[
            const SizedBox(height: 4),
            Text(
              eventEndDateError!,
              key: const Key('quote_event_end_date_error'),
              style: AppTextStyles.caption.copyWith(color: AppColors.error),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(
              'Preencha somente se o evento terminar em outro dia.',
              key: const Key('quote_event_end_date_hint'),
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
          if (dayTimesSection != null) ...[
            const SizedBox(height: 16),
            dayTimesSection!,
          ],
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
