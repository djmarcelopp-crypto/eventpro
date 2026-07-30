import 'package:flutter/material.dart';

import '../formatting/brazilian_date_format.dart';
import '../formatting/text_input_masks.dart';
import 'app_text_field.dart';

/// Shared format+range validation for the `DD/MM/AAAA` entry contract.
///
/// Used by both [AppDateField] (the persistent inline field) and
/// [AppDatePickerDialog] (the dialog behind every `showAppDatePicker` call),
/// so "is this text a valid, in-range date" is defined exactly once and
/// never duplicated across screens. Typed/pasted text and calendar
/// selections are both bound to the same [firstDate]/[lastDate], so the
/// range rule can never diverge between the two entry methods.
class AppDateEntryValidator {
  const AppDateEntryValidator({
    required this.firstDate,
    required this.lastDate,
    this.optional = true,
    this.requiredErrorText,
    this.invalidErrorText = defaultInvalidErrorText,
  });

  final DateTime firstDate;
  final DateTime lastDate;
  final bool optional;
  final String? requiredErrorText;
  final String invalidErrorText;

  static const defaultInvalidErrorText =
      'Data inválida. Use o formato DD/MM/AAAA.';
  static const defaultRequiredErrorText = 'Informe uma data.';

  bool isInRange(DateTime date) =>
      !date.isBefore(firstDate) && !date.isAfter(lastDate);

  String get rangeErrorText =>
      'Informe uma data entre ${BrazilianDateFormat.format(firstDate)} e '
      '${BrazilianDateFormat.format(lastDate)}.';

  /// [FormFieldValidator]-compatible: null when [text] is acceptable (empty
  /// and optional, or a valid in-range date), otherwise a user-facing error
  /// message. A required field left empty always returns a message, even
  /// without a custom [requiredErrorText].
  String? validate(String? text) {
    final value = (text ?? '').trim();
    if (value.isEmpty) {
      return optional ? null : (requiredErrorText ?? defaultRequiredErrorText);
    }
    final parsed = BrazilianDateFormat.tryParse(value);
    if (parsed == null) {
      return invalidErrorText;
    }
    return isInRange(parsed) ? null : rangeErrorText;
  }

  /// Parses [text] into a committable [DateTime], or null when it is empty,
  /// not a real calendar date, or outside [firstDate]/[lastDate]. Callers
  /// should keep whatever raw text the user typed on screen in every
  /// "returns null" case and rely on [validate] to surface *why*, instead
  /// of silently discarding it.
  DateTime? tryCommit(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final parsed = BrazilianDateFormat.tryParse(trimmed);
    if (parsed == null || !isInRange(parsed)) {
      return null;
    }
    return parsed;
  }
}

/// Opens the shared date entry dialog ([AppDatePickerDialog]) everywhere a
/// date is selected in the app.
///
/// Fixes the two smoke-test bugs found with the native [showDatePicker]: a
/// `helpText` that could truncate on desktop viewports, and a "switch to
/// keyboard input" sub-mode that silently drops custom input formatters
/// (the source of the unmasked-typing bug). This dialog carries its own
/// masked text field bound to the same [firstDate]/[lastDate] as the
/// calendar, so manual typing keeps working even for callers that don't
/// otherwise show a persistent text field (agenda, financial, logistics,
/// report filters).
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? initialDate,
  String helpText = 'Data',
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (dialogContext) => Localizations.override(
      context: dialogContext,
      locale: const Locale('pt', 'BR'),
      child: AppDatePickerDialog(
        firstDate: firstDate,
        lastDate: lastDate,
        initialDate: initialDate,
        title: helpText,
      ),
    ),
  );
}

/// Single shared dialog offering both a masked `DD/MM/AAAA` text field and a
/// calendar ([CalendarDatePicker]), both bound to [firstDate]/[lastDate], so
/// typed and calendar-picked dates always follow the identical range rule.
///
/// This is the one implementation of "dialog with manual entry + calendar"
/// in the app: every `showAppDatePicker` call site and [AppDateField]'s
/// calendar button open this same dialog, so range/format rules are never
/// duplicated between screens.
class AppDatePickerDialog extends StatefulWidget {
  const AppDatePickerDialog({
    super.key,
    required this.firstDate,
    required this.lastDate,
    this.initialDate,
    this.title = 'Data',
  });

  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime? initialDate;

  /// Short label shown above the entry field. Kept unconstrained (no
  /// `maxLines: 1` + ellipsis, unlike the native picker's header) so it
  /// wraps instead of truncating even if a caller passes a longer title.
  final String title;

  @override
  State<AppDatePickerDialog> createState() => _AppDatePickerDialogState();
}

class _AppDatePickerDialogState extends State<AppDatePickerDialog> {
  late final AppDateEntryValidator _validator;
  late final DateTime _calendarInitialDate;
  late final TextEditingController _controller;
  DateTime? _selected;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _validator = AppDateEntryValidator(
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      optional: false,
    );

    final requested = widget.initialDate ?? DateTime.now();
    _calendarInitialDate = requested.isBefore(widget.firstDate)
        ? widget.firstDate
        : (requested.isAfter(widget.lastDate) ? widget.lastDate : requested);
    _selected = widget.initialDate == null ? null : _calendarInitialDate;
    _controller = TextEditingController(
      text: _selected == null ? '' : BrazilianDateFormat.format(_selected!),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged(String text) {
    setState(() {
      _selected = _validator.tryCommit(text);
      _errorText = null;
    });
  }

  void _onCalendarChanged(DateTime date) {
    final formatted = BrazilianDateFormat.format(date);
    setState(() {
      _selected = date;
      _errorText = null;
      _controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    });
  }

  void _confirm() {
    final result = _selected ?? _validator.tryCommit(_controller.text);
    if (result == null) {
      setState(() => _errorText = _validator.validate(_controller.text));
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, maxLines: 2),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('app_date_picker_dialog_text_field'),
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [BrazilianDateInputFormatter()],
              decoration: InputDecoration(
                labelText: 'Data',
                hintText: 'DD/MM/AAAA',
                errorText: _errorText,
              ),
              onChanged: _onTextChanged,
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 12),
            // CalendarDatePicker paginates months through an internal
            // PageView (a Viewport), which cannot compute intrinsic
            // dimensions. AlertDialog's content column needs a concrete
            // size to lay it out, hence the explicit SizedBox instead of
            // letting it size itself.
            SizedBox(
              width: 320,
              height: 340,
              child: CalendarDatePicker(
                key: const Key('app_date_picker_dialog_calendar'),
                initialDate: _calendarInitialDate,
                firstDate: widget.firstDate,
                lastDate: widget.lastDate,
                onDateChanged: _onCalendarChanged,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('app_date_picker_dialog_cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(
          key: const Key('app_date_picker_dialog_confirm'),
          onPressed: _confirm,
          child: const Text('OK'),
        ),
      ],
    );
  }
}

/// Single shared component for date entry: a text field masked as
/// `DD/MM/AAAA` (typing and pasting both auto-insert the slashes) plus a
/// calendar button that opens [showAppDatePicker]. Both affordances commit
/// through the same [onChanged] callback, so callers only ever deal with a
/// [DateTime]. The field always displays the committed value as
/// `DD/MM/AAAA`; presentation formats (e.g. month names) are the
/// responsibility of read-only summaries/PDFs, never of this editable
/// field.
///
/// Format and range validation (is the typed text a real, in-bounds
/// calendar date?) are handled internally via [AppDateEntryValidator].
/// Extra business-rule validation (e.g. "cannot be in the past") stays the
/// caller's responsibility, same as before this widget existed.
class AppDateField extends StatefulWidget {
  const AppDateField({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.hint,
    this.initialPickerDate,
    this.optional = true,
    this.enabled = true,
    this.requiredErrorText,
    this.invalidErrorText = AppDateEntryValidator.defaultInvalidErrorText,
    this.helpText = 'Data',
    this.textInputAction,
  });

  /// Key applied to the underlying text field (and used to derive the
  /// calendar button's key as `'${fieldKey}_calendar_button'`). Kept
  /// separate from [Widget.key] so `find.byKey` in tests resolves to a
  /// single, unambiguous widget instead of matching this wrapper too.
  final Key fieldKey;
  final String label;
  final String? hint;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime? initialPickerDate;
  final bool optional;
  final bool enabled;
  final String? requiredErrorText;
  final String invalidErrorText;
  final String helpText;
  final TextInputAction? textInputAction;

  @override
  State<AppDateField> createState() => _AppDateFieldState();
}

class _AppDateFieldState extends State<AppDateField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  DateTime? _committedValue;

  AppDateEntryValidator get _validator => AppDateEntryValidator(
    firstDate: widget.firstDate,
    lastDate: widget.lastDate,
    optional: widget.optional,
    requiredErrorText: widget.requiredErrorText,
    invalidErrorText: widget.invalidErrorText,
  );

  @override
  void initState() {
    super.initState();
    _committedValue = widget.value;
    _controller = TextEditingController(text: _displayText(widget.value))
      ..addListener(() => setState(() {}));
    _focusNode = FocusNode()..addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant AppDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _committedValue) {
      return;
    }
    if (_focusNode.hasFocus) {
      return;
    }

    final raw = _controller.text.trim();
    final hasUncommittedRawText =
        raw.isNotEmpty && _validator.tryCommit(raw) == null;
    if (hasUncommittedRawText) {
      // The field is still showing invalid/partial text. Never wipe it
      // back to the previous DateTime or to empty — the validator must
      // remain able to surface the error against the raw input.
      return;
    }

    _committedValue = widget.value;
    final text = _displayText(widget.value);
    // Deferred: mutating the controller synchronously here would notify
    // the ancestor Form mid-rebuild (this runs inside Element.update),
    // which triggers "setState() called during build".
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.text != text) {
        _controller.text = text;
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  String _displayText(DateTime? date) =>
      date == null ? '' : BrazilianDateFormat.format(date);

  void _handleFocusChange() {
    if (_focusNode.hasFocus) {
      if (widget.value != null) {
        _controller.text = BrazilianDateFormat.format(widget.value!);
      }
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    } else {
      _commitFromText();
    }
  }

  /// Clears the previously committed [DateTime] and notifies the caller with
  /// `null` exactly once, while leaving [_controller] untouched so the raw
  /// invalid/partial/out-of-range text stays visible for the validator.
  void _invalidateCommittedValue() {
    if (_committedValue == null) {
      return;
    }
    _committedValue = null;
    widget.onChanged(null);
  }

  void _commitFromText() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      if (_committedValue != null) {
        _committedValue = null;
        widget.onChanged(null);
      }
      return;
    }

    final parsed = _validator.tryCommit(text);
    if (parsed == null) {
      // Text is non-empty but not a valid in-range date. Drop the previous
      // committed value so callers cannot silently persist a stale DateTime
      // while the field still shows the bad text.
      _invalidateCommittedValue();
      return;
    }

    if (parsed != _committedValue) {
      _committedValue = parsed;
      widget.onChanged(parsed);
    }
    _controller.text = _displayText(parsed);
  }

  void _handleChanged(String text) {
    if (text.isEmpty) {
      if (_committedValue != null) {
        _committedValue = null;
        widget.onChanged(null);
      }
      return;
    }

    final parsed = _validator.tryCommit(text);
    if (parsed == null) {
      _invalidateCommittedValue();
      return;
    }

    if (parsed != _committedValue) {
      _committedValue = parsed;
      widget.onChanged(parsed);
    }
  }

  Future<void> _openCalendar() async {
    final initial = widget.value ?? widget.initialPickerDate ?? DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      helpText: widget.helpText,
    );
    if (picked == null || !mounted) {
      return;
    }

    _committedValue = picked;
    _controller.text = _displayText(picked);
    widget.onChanged(picked);
  }

  void _clear() {
    _committedValue = null;
    _controller.clear();
    widget.onChanged(null);
  }

  String? _validate(String? text) => _validator.validate(text);

  @override
  Widget build(BuildContext context) {
    final calendarButtonKey = _calendarButtonKeyFor(widget.fieldKey);

    return AppTextField(
      key: widget.fieldKey,
      label: widget.label,
      hint: widget.hint,
      controller: _controller,
      focusNode: _focusNode,
      enabled: widget.enabled,
      keyboardType: TextInputType.number,
      textInputAction: widget.textInputAction,
      inputFormatters: [BrazilianDateInputFormatter()],
      onChanged: _handleChanged,
      validator: _validate,
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: calendarButtonKey,
            icon: const Icon(Icons.calendar_today_outlined, size: 20),
            onPressed: widget.enabled ? _openCalendar : null,
          ),
          if (widget.optional && _controller.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: widget.enabled ? _clear : null,
            ),
        ],
      ),
    );
  }
}

Key? _calendarButtonKeyFor(Key fieldKey) {
  if (fieldKey is ValueKey<String>) {
    return ValueKey('${fieldKey.value}_calendar_button');
  }
  return null;
}
