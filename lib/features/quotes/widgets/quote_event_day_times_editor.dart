import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_text_field.dart';
import '../utils/quote_date_formatter.dart';
import '../utils/quote_event_day_times_draft.dart';
import '../utils/quote_time_formatter.dart';

/// Editor da FORMA TEMPORAL de um evento multi-dia.
///
/// Três escolhas, e a diferença entre elas é o que o operador precisa enxergar:
///
/// * **Faixa contínua** — um bloco de ponta a ponta. É o casamento que começa às
///   18:00 e termina às 02:00 do dia seguinte: UMA ocupação, não duas.
/// * **Mesmo horário todos os dias** — cada dia na mesma janela; as noites
///   ficam livres. Não gera nenhuma linha no banco: o par global do evento já
///   responde por todos os dias.
/// * **Horário por dia** — um campo por dia abrangido, para um congresso em que
///   cada dia tem a sua programação.
///
/// O widget só desenha: a escolha, os overrides e a normalização do que é
/// gravado vivem em [QuoteEventDayTimesDraft]. Em evento de um dia ele não
/// renderiza nada — `per_day` em um único dia é idêntico ao contínuo, então
/// oferecer a escolha seria ruído.
class QuoteEventDayTimesEditor extends StatefulWidget {
  const QuoteEventDayTimesEditor({
    super.key,
    required this.days,
    required this.draft,
    required this.defaultStartText,
    required this.defaultEndText,
    required this.onDraftChanged,
    this.enabled = true,
  });

  /// Dias civis abrangidos pelo evento, em ordem. A fonte é
  /// `QuoteEventSnapshot.coveredCivilDates`, o mesmo ponto único do motor de
  /// disponibilidade.
  final List<DateTime> days;

  final QuoteEventDayTimesDraft draft;

  /// Par global do evento como TEXTO — é o padrão que cada dia herda e o valor
  /// inicial do seletor de horário de um dia ainda não ajustado.
  final String defaultStartText;
  final String defaultEndText;

  final ValueChanged<QuoteEventDayTimesDraft> onDraftChanged;

  final bool enabled;

  static const continuousLabel = 'Faixa contínua';
  static const sameEveryDayLabel = 'Mesmo horário';
  static const perDayLabel = 'Horário por dia';

  static const noDaysHint =
      'Informe a data e a data final do evento para '
      'programar cada dia.';

  @override
  State<QuoteEventDayTimesEditor> createState() =>
      _QuoteEventDayTimesEditorState();
}

class _QuoteEventDayTimesEditorState extends State<QuoteEventDayTimesEditor> {
  /// Um controller por (dia, campo). Vive aqui, e não na tela do orçamento,
  /// porque só este widget sabe quais dias existem — e assim a tela não precisa
  /// criar e descartar controllers a cada mudança de faixa.
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _syncControllers();
  }

  @override
  void didUpdateWidget(QuoteEventDayTimesEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncControllers();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Mantém o texto exibido igual ao valor efetivo do dia (override ou padrão
  /// global).
  ///
  /// É rodar isto a cada reconstrução que faz o campo voltar sozinho ao padrão
  /// quando o operador limpa o dia, e acompanhar o padrão quando ele muda o
  /// horário global.
  void _syncControllers() {
    for (final day in widget.days) {
      for (final isStart in const [true, false]) {
        final controller = _controllerFor(day, isStart: isStart);
        final text = _effectiveText(day, isStart: isStart);
        if (controller.text != text) {
          controller.text = text;
        }
      }
    }
  }

  TextEditingController _controllerFor(DateTime day, {required bool isStart}) {
    final key = '${QuoteDateFormatter.dayKey(day)}|${isStart ? 's' : 'e'}';
    return _controllers.putIfAbsent(key, TextEditingController.new);
  }

  String _effectiveText(DateTime day, {required bool isStart}) {
    final override = widget.draft.overrideFor(day);
    final overrideText = isStart ? override?.startTime : override?.endTime;
    return overrideText ??
        (isStart ? widget.defaultStartText : widget.defaultEndText);
  }

  bool _isCustomized(DateTime day, {required bool isStart}) {
    final override = widget.draft.overrideFor(day);
    if (override == null) {
      return false;
    }
    final overrideText = isStart ? override.startTime : override.endTime;
    return overrideText != null;
  }

  void _emit(QuoteEventDayTimesDraft draft) {
    if (draft == widget.draft) {
      return;
    }
    widget.onDraftChanged(draft);
  }

  Future<void> _pick(DateTime day, {required bool isStart}) async {
    final current = QuoteTimeFormatter.parse(
      _effectiveText(day, isStart: isStart),
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: current == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: current.hour, minute: current.minute),
    );

    if (picked == null || !mounted) {
      return;
    }

    final value = QuoteTimeFormatter.format(
      TimeOfDayValue(hour: picked.hour, minute: picked.minute),
    );
    _emit(
      isStart
          ? widget.draft.setStartTime(day, value)
          : widget.draft.setEndTime(day, value),
    );
  }

  void _clear(DateTime day, {required bool isStart}) {
    _emit(
      isStart
          ? widget.draft.setStartTime(day, null)
          : widget.draft.setEndTime(day, null),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Evento de um dia (ou sem faixa): nenhuma escolha a fazer. O contínuo e o
    // por-dia produzem o mesmo intervalo, e mostrar os controles sugeriria uma
    // diferença que não existe.
    if (widget.days.length < 2) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Como o evento ocupa os dias', style: AppTextStyles.bodyMedium),
        const SizedBox(height: 4),
        Text(_choiceHint, style: AppTextStyles.caption),
        const SizedBox(height: 12),
        _modeSelector(),
        if (widget.draft.showsDayRows) ...[
          const SizedBox(height: 16),
          Text(_dayRowsHint, style: AppTextStyles.caption),
          const SizedBox(height: 12),
          for (final day in widget.days) _dayRow(day),
        ],
      ],
    );
  }

  String get _choiceHint {
    return switch (widget.draft.choice) {
      QuoteEventDayTimesChoice.continuous =>
        'O evento ocupa do primeiro horário ao último, sem interrupção — '
            'inclusive a madrugada entre os dias.',
      QuoteEventDayTimesChoice.sameEveryDay =>
        'Todos os dias usam o horário inicial e final acima. Os intervalos '
            'entre um dia e outro ficam livres.',
      QuoteEventDayTimesChoice.perDay =>
        'Ajuste os dias que forem diferentes. Os dias sem ajuste seguem o '
            'horário acima.',
    };
  }

  String get _dayRowsHint {
    final customized = widget.draft.overrideCountFor(widget.days);
    if (customized == 0) {
      return 'Nenhum dia ajustado: todos seguem o horário acima.';
    }
    return customized == 1
        ? '1 dia com horário próprio.'
        : '$customized dias com horário próprio.';
  }

  Widget _modeSelector() {
    // LayoutBuilder + dropdown no estreito, como no seletor de tipo do catálogo:
    // três rótulos não cabem lado a lado em telefone.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 420) {
          return DropdownButtonFormField<QuoteEventDayTimesChoice>(
            key: const Key('quote_event_day_times_mode_dropdown'),
            initialValue: widget.draft.choice,
            decoration: const InputDecoration(labelText: 'Ocupação dos dias'),
            items: [
              for (final choice in QuoteEventDayTimesChoice.values)
                DropdownMenuItem(
                  value: choice,
                  child: Text(_choiceLabel(choice)),
                ),
            ],
            onChanged: widget.enabled
                ? (choice) {
                    if (choice != null) {
                      _emit(widget.draft.withChoice(choice));
                    }
                  }
                : null,
          );
        }

        return SegmentedButton<QuoteEventDayTimesChoice>(
          key: const Key('quote_event_day_times_mode'),
          segments: [
            for (final choice in QuoteEventDayTimesChoice.values)
              ButtonSegment(
                value: choice,
                label: Text(_choiceLabel(choice)),
                enabled: widget.enabled,
              ),
          ],
          selected: {widget.draft.choice},
          onSelectionChanged: widget.enabled
              ? (selection) => _emit(widget.draft.withChoice(selection.first))
              : null,
        );
      },
    );
  }

  static String _choiceLabel(QuoteEventDayTimesChoice choice) {
    return switch (choice) {
      QuoteEventDayTimesChoice.continuous =>
        QuoteEventDayTimesEditor.continuousLabel,
      QuoteEventDayTimesChoice.sameEveryDay =>
        QuoteEventDayTimesEditor.sameEveryDayLabel,
      QuoteEventDayTimesChoice.perDay => QuoteEventDayTimesEditor.perDayLabel,
    };
  }

  Widget _dayRow(DateTime day) {
    final key = QuoteDateFormatter.dayKey(day);
    final customized = widget.draft.hasOverrideFor(day);

    return Padding(
      key: Key('quote_event_day_row_$key'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_dayLabel(day), style: AppTextStyles.bodyMedium),
                  Text(
                    customized ? 'próprio' : 'padrão',
                    key: Key('quote_event_day_status_$key'),
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: _dayTimeField(day, isStart: true)),
          const SizedBox(width: 12),
          Expanded(child: _dayTimeField(day, isStart: false)),
        ],
      ),
    );
  }

  Widget _dayTimeField(DateTime day, {required bool isStart}) {
    final key = QuoteDateFormatter.dayKey(day);
    final customized = _isCustomized(day, isStart: isStart);

    return AppTextField(
      key: Key('quote_event_day_${isStart ? 'start' : 'end'}_$key'),
      label: isStart ? 'Início' : 'Fim',
      hint: '--:--',
      controller: _controllerFor(day, isStart: isStart),
      readOnly: true,
      enabled: widget.enabled,
      onTap: widget.enabled ? () => _pick(day, isStart: isStart) : null,
      suffixIcon: customized && widget.enabled
          ? IconButton(
              key: Key(
                'quote_event_day_clear_${isStart ? 'start' : 'end'}_$key',
              ),
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => _clear(day, isStart: isStart),
            )
          : const Icon(Icons.access_time, size: 20),
    );
  }

  /// `07/11 · sáb` — o dia precisa ser reconhecível de relance numa lista que
  /// pode ter quinze linhas.
  static String _dayLabel(DateTime day) {
    final date = DateTime(day.year, day.month, day.day);
    final dayNumber = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$dayNumber/$month · ${_weekDayLabels[date.weekday - 1]}';
  }

  static const _weekDayLabels = [
    'seg',
    'ter',
    'qua',
    'qui',
    'sex',
    'sáb',
    'dom',
  ];
}
