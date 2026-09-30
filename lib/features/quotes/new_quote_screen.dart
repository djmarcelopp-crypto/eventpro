import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';

import '../catalog/models/catalog_item.dart';
import '../catalog/providers/catalog_provider.dart';
import '../catalog/utils/brazilian_currency_input_formatter.dart';
import '../clients/models/client.dart';
import '../clients/providers/clients_provider.dart';
import '../clients/utils/client_display_formatter.dart';
import 'models/quote.dart';
import 'models/quote_client_snapshot.dart';
import 'models/quote_company_snapshot.dart';
import 'models/quote_edit_mode.dart';
import 'models/quote_event_snapshot.dart';
import 'models/quote_line_draft.dart';
import 'models/quote_line_item.dart';
import 'models/quote_status.dart';
import 'providers/quote_clock_provider.dart';
import 'providers/quote_company_logo_storage_provider.dart';
import 'providers/quotes_provider.dart';
import '../settings/providers/company_profile_provider.dart';
import 'state/quote_form_state.dart';
import 'utils/quote_form_defaults.dart';
import 'utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'utils/quote_form_initializer.dart';
import 'utils/quote_line_draft_saver.dart';
import 'utils/quote_date_formatter.dart';
import 'utils/quote_draft_id_generator.dart';
import 'utils/quote_event_day_times_draft.dart';
import 'utils/quote_event_revision_service.dart';
import 'utils/quote_form_validators.dart';
import 'utils/quote_money.dart';
import 'utils/quote_package_component_mapper.dart';
import 'utils/quote_money_display.dart';
import 'utils/quote_time_formatter.dart';
import 'widgets/quote_catalog_item_selector.dart';
import 'widgets/quote_client_selector.dart';
import 'widgets/quote_event_day_times_editor.dart';
import 'widgets/quote_event_section.dart';
import 'widgets/quote_financial_summary.dart';
import 'widgets/quote_line_editor.dart';
import 'widgets/quote_company_profile_banner.dart';
import 'widgets/quote_event_revision_notice.dart';
import 'widgets/quote_validity_notes_section.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';

class NewQuoteScreen extends ConsumerStatefulWidget {
  const NewQuoteScreen({super.key, this.quoteId});

  final String? quoteId;

  bool get isEditing => quoteId != null;

  @override
  ConsumerState<NewQuoteScreen> createState() => _NewQuoteScreenState();
}

class _NewQuoteScreenState extends ConsumerState<NewQuoteScreen> {
  static const _maxContentWidth = 720.0;
  static const _fieldSpacing = 16.0;

  final _formKey = GlobalKey<FormState>();
  final _draftIdGenerator = QuoteDraftIdGenerator();

  final _eventNameController = TextEditingController();
  final _eventTypeController = TextEditingController();
  final _eventHonoreeNameController = TextEditingController();
  final _eventStartTimeController = TextEditingController();
  final _eventEndTimeController = TextEditingController();
  final _eventVenueController = TextEditingController();
  final _eventAddressController = TextEditingController();
  final _guestCountController = TextEditingController();
  final _discountController = TextEditingController();
  final _freightController = TextEditingController();
  final _notesController = TextEditingController();
  final _internalNotesController = TextEditingController();
  final _guaranteesController = TextEditingController();

  final Map<String, TextEditingController> _quantityControllers = {};
  final Map<String, TextEditingController> _priceControllers = {};

  String? _selectedClientId;
  DateTime? _validUntil;
  DateTime? _eventDate;

  /// Data final do evento (v34). `null` = evento de um único dia.
  DateTime? _eventEndDate;

  /// Forma temporal do evento ao longo dos dias (v36). Contínuo por padrão —
  /// o estado de todo orçamento anterior à v36.
  QuoteEventDayTimesDraft _dayTimesDraft = QuoteEventDayTimesDraft.continuous;

  TimeOfDayValue? _startTime;
  TimeOfDayValue? _endTime;
  final List<QuoteLineDraft> _lines = [];

  bool _isDirty = false;
  bool _formSaved = false;
  bool _discardConfirmed = false;
  bool _saving = false;
  bool _initializedForEdit = false;
  bool _defaultsApplied = false;
  bool _applyingDefaults = false;
  String? _editingQuoteId;

  String? _clientError;
  String? _linesError;
  String? _guestCountError;
  String? _validUntilError;

  /// Erro da data final do evento (v34): data final anterior à inicial.
  String? _eventEndDateError;

  String? _saveError;

  /// Aviso neutro do modo revisão (ex.: nada foi alterado). Separado de
  /// [_saveError] porque não é erro e não deve ser pintado de vermelho.
  String? _revisionNotice;

  bool get _isEditing => widget.quoteId != null;

  /// Regime da tela. A tela é única; o que muda é o que cada estado libera.
  QuoteEditMode get _editMode {
    if (!_isEditing) {
      return QuoteEditMode.creation;
    }
    final quote = ref.read(quotesProvider.notifier).findById(widget.quoteId!);
    if (quote == null) {
      return QuoteEditMode.locked;
    }
    return QuoteEditModeResolver.resolve(quote.status);
  }

  bool get _isRevisionMode => _editMode == QuoteEditMode.eventRevision;

  bool get _canPopWithoutDialog =>
      !_saving && (!_isDirty || _formSaved || _discardConfirmed);

  @override
  void initState() {
    super.initState();
    if (!_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _applyNewQuoteDefaultsOnce();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _initializeForEditIfNeeded();
      });
    }

    for (final controller in [
      _eventNameController,
      _eventTypeController,
      _eventHonoreeNameController,
      _eventVenueController,
      _eventAddressController,
      _guestCountController,
      _discountController,
      _freightController,
      _notesController,
      _internalNotesController,
      _guaranteesController,
    ]) {
      controller.addListener(_markDirty);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initializeForEditIfNeeded();
  }

  @override
  void didUpdateWidget(covariant NewQuoteScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quoteId == widget.quoteId) {
      return;
    }

    // A tela passou a editar OUTRO orçamento. Sem este reset, o estado do
    // orçamento anterior sobreviveria (o GoRouter reaproveita o elemento da
    // rota, já que a rota é a mesma e só o path param muda) e o formulário
    // mostraria — e salvaria — os dados errados.
    _initializedForEdit = false;
    _editingQuoteId = null;
    _isDirty = false;
    _formSaved = false;
    _discardConfirmed = false;
    _saveError = null;
    _revisionNotice = null;
    _guestCountError = null;
    _validUntilError = null;
    _clientError = null;
    _linesError = null;
    _applyingDefaults = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _applyingDefaults = false;
      _initializeForEditIfNeeded();
    });
  }

  void _applyNewQuoteDefaultsOnce() {
    if (_defaultsApplied || _isEditing || !mounted) {
      return;
    }

    _defaultsApplied = true;
    final now = ref.read(quoteClockProvider)();
    final profile = ref.read(companyProfileProvider);
    final defaults = QuoteFormDefaults.fromCompanyProfile(profile, clock: now);

    _applyingDefaults = true;
    try {
      setState(() {
        _validUntil = defaults.validUntil;
        if (defaults.publicNotes.isNotEmpty) {
          _notesController.text = defaults.publicNotes;
        }
      });
    } finally {
      _applyingDefaults = false;
    }
  }

  void _initializeForEditIfNeeded() {
    if (!_isEditing || _initializedForEdit) {
      return;
    }

    final quote = ref.read(quotesProvider.notifier).findById(widget.quoteId!);
    if (quote == null) {
      return;
    }

    // Orçamento enviado/recusado/cancelado não entra na tela: nada a editar.
    if (!QuoteEditModeResolver.resolve(quote.status).isEditable) {
      _initializedForEdit = true;
      return;
    }

    _applyQuoteToForm(quote);
    _initializedForEdit = true;
    _editingQuoteId = quote.id;
  }

  void _applyQuoteToForm(Quote quote) {
    final values = QuoteFormInitializer.fromQuote(quote);

    _selectedClientId = values.selectedClientId;
    _validUntil = values.validUntil;
    _eventDate = values.eventDate;
    _eventEndDate = values.eventEndDate;
    _dayTimesDraft = values.eventDayTimesDraft;
    _startTime = QuoteTimeFormatter.parse(values.eventStartTimeText);
    _endTime = QuoteTimeFormatter.parse(values.eventEndTimeText);

    _eventNameController.text = values.eventName;
    _eventTypeController.text = values.eventType;
    _eventHonoreeNameController.text = values.honoreeName;
    _eventStartTimeController.text = values.eventStartTimeText;
    _eventEndTimeController.text = values.eventEndTimeText;
    _eventVenueController.text = values.eventVenueName;
    _eventAddressController.text = values.eventAddress;
    _guestCountController.text = values.guestCountText;
    _discountController.text = values.discountText;
    _freightController.text = values.freightText;
    _notesController.text = values.notes;
    _internalNotesController.text = values.internalNotes;
    _guaranteesController.text = values.guarantees;

    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    for (final controller in _priceControllers.values) {
      controller.dispose();
    }
    _quantityControllers.clear();
    _priceControllers.clear();
    _lines.clear();

    for (var i = 0; i < quote.items.length; i++) {
      final draftId = _draftIdGenerator.nextLineDraftId();
      final draft = QuoteFormInitializer.lineDraftFromItem(
        quote.items[i],
        draftId: draftId,
      );

      final quantityController = TextEditingController(
        text: draft.quantityText,
      );
      final priceController = TextEditingController(text: draft.priceText);
      quantityController.addListener(_markDirty);
      priceController.addListener(_markDirty);

      _quantityControllers[draftId] = quantityController;
      _priceControllers[draftId] = priceController;
      _lines.add(draft);
    }

    setState(() {
      _isDirty = false;
      _clientError = null;
      _linesError = null;
      _guestCountError = null;
      _validUntilError = null;
      _saveError = null;
    });
  }

  CatalogItem? _findCatalogItem(String id) {
    final items = ref.read(catalogProvider);
    for (final item in items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  String? _catalogWarningForLine(QuoteLineDraft draft) {
    if (!draft.isExistingLine) {
      return null;
    }

    final availability = QuoteLineCatalogStatus.resolve(
      isExistingLine: draft.isExistingLine,
      catalogItemId: draft.catalogItemId,
      catalogItem: _findCatalogItem(draft.catalogItemId),
    );

    return QuoteLineCatalogStatus.warningMessage(availability);
  }

  @override
  void dispose() {
    _eventNameController.dispose();
    _eventTypeController.dispose();
    _eventHonoreeNameController.dispose();
    _eventStartTimeController.dispose();
    _eventEndTimeController.dispose();
    _eventVenueController.dispose();
    _eventAddressController.dispose();
    _guestCountController.dispose();
    _discountController.dispose();
    _freightController.dispose();
    _notesController.dispose();
    _internalNotesController.dispose();
    _guaranteesController.dispose();
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    for (final controller in _priceControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _markDirty() {
    if (_applyingDefaults) {
      return;
    }
    setState(() {
      _isDirty = true;
    });
  }

  QuoteFinancialSummaryData get _summary {
    return QuoteFormState.calculateSummary(
      lines: _lines,
      discountText: _discountController.text,
      freightText: _freightController.text,
    );
  }

  Client? get _selectedClient {
    if (_selectedClientId == null) {
      return null;
    }
    return ref.read(clientsProvider.notifier).findById(_selectedClientId!);
  }

  Future<bool?> _showDiscardDialog() {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Descartar alterações?'),
          content: const Text('As alterações não salvas serão perdidas.'),
          actions: [
            TextButton(
              key: const Key('quote_discard_cancel_button'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('quote_discard_confirm_button'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(
                'Descartar',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleBack() async {
    if (_saving) {
      return;
    }

    if (_canPopWithoutDialog) {
      if (context.canPop()) {
        context.pop();
      }
      return;
    }

    final discard = await _showDiscardDialog();
    if (discard == true && mounted) {
      setState(() {
        _discardConfirmed = true;
        _isDirty = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && context.canPop()) {
          context.pop();
        }
      });
    }
  }

  Future<void> _openClientSelector() async {
    final clients = ref.read(clientsProvider);
    final selected = await showQuoteClientSelector(
      context: context,
      clients: clients,
      selectedClientId: _selectedClientId,
    );

    if (selected == null || !mounted) {
      return;
    }

    setState(() {
      _selectedClientId = selected.id;
      _clientError = null;
    });
    _markDirty();
  }

  Future<void> _openCatalogSelector() async {
    final items = ref.read(catalogProvider);
    final existingIds = {for (final line in _lines) line.catalogItemId};

    final selectedItems = await showQuoteCatalogItemSelector(
      context: context,
      items: items,
      existingCatalogItemIds: existingIds,
    );

    if (selectedItems == null || selectedItems.isEmpty || !mounted) {
      return;
    }

    for (final item in selectedItems) {
      if (existingIds.add(item.id)) {
        _addLineFromCatalog(item);
      }
    }
  }

  void _addLineFromCatalog(CatalogItem item) {
    final draftId = _draftIdGenerator.nextLineDraftId();
    final quantityController = TextEditingController(text: '1');
    final priceController = TextEditingController(
      text: QuoteMoneyDisplay.formatForInput(
        QuoteMoney.reaisToCents(item.price),
      ),
    );

    quantityController.addListener(_markDirty);
    priceController.addListener(_markDirty);

    _quantityControllers[draftId] = quantityController;
    _priceControllers[draftId] = priceController;

    setState(() {
      _lines.add(
        QuoteLineDraft(
          draftId: draftId,
          catalogItemId: item.id,
          name: item.name,
          description: item.description,
          unit: item.unit,
          quantityText: '1',
          priceText: priceController.text,
          isExistingLine: false,
          packageComponents: item.isPackage
              ? QuotePackageComponentMapper.fromCatalogComponents(
                  item.components,
                )
              : null,
        ),
      );
      _linesError = null;
    });
    _markDirty();
  }

  void _removeLine(String draftId) {
    _quantityControllers.remove(draftId)?.dispose();
    _priceControllers.remove(draftId)?.dispose();

    setState(() {
      _lines.removeWhere((line) => line.draftId == draftId);
    });
    _markDirty();
  }

  void _syncLineText(
    String draftId, {
    String? quantityText,
    String? priceText,
  }) {
    final index = _lines.indexWhere((line) => line.draftId == draftId);
    if (index < 0) {
      return;
    }

    setState(() {
      _lines[index] = _lines[index].copyWith(
        quantityText: quantityText ?? _lines[index].quantityText,
        priceText: priceText ?? _lines[index].priceText,
      );
    });
    _markDirty();
  }

  void _onValidUntilChanged(DateTime? date) {
    final validationClock = ref.read(quoteClockProvider)();
    setState(() {
      _validUntil = date;
      _validUntilError = QuoteFormValidators.validateValidUntil(
        date,
        validationClock,
      );
      _markDirty();
    });
  }

  void _onEventDateChanged(DateTime? date) {
    setState(() {
      _eventDate = date;
      // A data inicial mudou: a data final precisa ser reavaliada contra ela.
      _eventEndDateError = QuoteFormValidators.validateEventEndDate(
        date,
        _eventEndDate,
      );
      _markDirty();
    });
  }

  void _onEventEndDateChanged(DateTime? date) {
    setState(() {
      _eventEndDate = date;
      _eventEndDateError = QuoteFormValidators.validateEventEndDate(
        _eventDate,
        date,
      );
      _markDirty();
    });
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: _startTime!.hour, minute: _startTime!.minute),
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _startTime = TimeOfDayValue(hour: picked.hour, minute: picked.minute);
      _eventStartTimeController.text = QuoteTimeFormatter.format(_startTime!);
      _markDirty();
    });
  }

  void _clearStartTime() {
    setState(() {
      _startTime = null;
      _eventStartTimeController.clear();
      _markDirty();
    });
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: _endTime!.hour, minute: _endTime!.minute),
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _endTime = TimeOfDayValue(hour: picked.hour, minute: picked.minute);
      _eventEndTimeController.text = QuoteTimeFormatter.format(_endTime!);
      _markDirty();
    });
  }

  void _clearEndTime() {
    setState(() {
      _endTime = null;
      _eventEndTimeController.clear();
      _markDirty();
    });
  }

  bool _validateBeforeSave() {
    // Run FormField validators (including AppDateField format/range checks)
    // before the module-specific business rules so a field that still shows
    // invalid/partial text cannot silently save its previous DateTime.
    final formValid = _formKey.currentState?.validate() ?? false;
    var isValid = formValid;
    String? clientError;
    String? linesError;
    String? guestCountError;
    String? validUntilError;

    clientError = QuoteFormValidators.validateClientSelection(
      _selectedClientId,
    );
    if (clientError != null) {
      isValid = false;
    }

    linesError = QuoteFormValidators.validateLinesNotEmpty(_lines);
    if (linesError != null) {
      isValid = false;
    }

    for (final line in _lines) {
      final calculation = QuoteFormState.calculateLine(line);
      if (!calculation.isValid) {
        isValid = false;
      }
    }

    guestCountError = QuoteFormValidators.validateGuestCount(
      _guestCountController.text,
    );
    if (guestCountError != null) {
      isValid = false;
    }

    final validationClock = ref.read(quoteClockProvider)();
    validUntilError = QuoteFormValidators.validateValidUntil(
      _validUntil,
      validationClock,
    );
    if (validUntilError != null) {
      isValid = false;
    }

    final discountError = QuoteFormValidators.validateDiscount(
      _discountController.text,
      subtotalCents: _summary.subtotalCents,
    );
    if (discountError != null) {
      isValid = false;
    }

    final freightError = QuoteFormValidators.validateFreight(
      _freightController.text,
    );
    if (freightError != null) {
      isValid = false;
    }

    setState(() {
      _clientError = clientError;
      _linesError = linesError;
      _guestCountError = guestCountError;
      _validUntilError = validUntilError;
      _saveError = null;
    });

    return isValid;
  }

  List<QuoteLineItem>? _buildLineItemsForSave() {
    final result = QuoteLineDraftSaver.buildLineItems(
      drafts: _lines,
      findCatalogItem: _findCatalogItem,
    );

    if (!result.isSuccess) {
      setState(() {
        _saveError = result.errorMessage;
      });
      return null;
    }

    return result.items;
  }

  Future<void> _save({bool openPdfAfterSave = false}) async {
    if (_saving) {
      return;
    }

    if (_isRevisionMode) {
      await _saveEventRevision();
      return;
    }

    if (!_validateBeforeSave()) {
      return;
    }

    final client = _selectedClient;
    if (client == null) {
      setState(() {
        _saveError = 'Cliente não encontrado. Selecione outro cliente.';
      });
      return;
    }

    final lineItems = _buildLineItemsForSave();
    if (lineItems == null) {
      return;
    }

    setState(() {
      _saving = true;
      _saveError = null;
    });

    final now = ref.read(quoteClockProvider)();
    final quoteId = _isEditing
        ? _editingQuoteId!
        : now.microsecondsSinceEpoch.toString();
    final logoCoordinator = QuoteNewDraftCompanySnapshotCoordinator(
      logoStorage: ref.read(quoteCompanyLogoStorageProvider),
    );

    String? copiedLogoReference;
    QuoteCompanySnapshot? companySnapshot;

    try {
      if (!_isEditing) {
        final profile = ref.read(companyProfileProvider);
        final snapshotResult = await logoCoordinator.build(
          profile: profile,
          quoteId: quoteId,
          timestamp: now,
        );
        companySnapshot = snapshotResult.snapshot;
        copiedLogoReference = snapshotResult.copiedLogoReference;
      }

      final draft = Quote(
        id: quoteId,
        number: 'IGNORED',
        status: QuoteStatus.draft,
        clientSnapshot: QuoteClientSnapshot.fromClient(client),
        eventSnapshot: _buildEventSnapshot(),
        items: lineItems,
        subtotalCents: 0,
        discountCents: _summary.discountCents,
        freightCents: _summary.freightCents,
        totalCents: 0,
        statusHistory: const [],
        validUntil: _validUntil,
        notes: _optionalText(_notesController.text),
        internalNotes: _optionalText(_internalNotesController.text),
        guarantees: _optionalText(_guaranteesController.text),
        companySnapshot: companySnapshot,
        createdAt: now,
        updatedAt: now,
      );

      final success = _isEditing
          ? await ref.read(quotesProvider.notifier).updateQuote(draft)
          : await ref.read(quotesProvider.notifier).addQuote(draft);

      if (!success) {
        if (!_isEditing) {
          await logoCoordinator.rollbackCopiedLogo(copiedLogoReference);
        }

        if (!mounted) {
          return;
        }

        setState(() {
          _saving = false;
          _saveError = _isEditing
              ? 'Não foi possível atualizar o orçamento.'
              : 'Não foi possível salvar o orçamento.';
        });
        return;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _formSaved = true;
        _isDirty = false;
        _saving = false;
      });

      if (openPdfAfterSave) {
        context.go(AppRoutes.quotesPdf(quoteId));
      } else {
        context.pop(true);
      }
    } catch (_) {
      if (!_isEditing) {
        await logoCoordinator.rollbackCopiedLogo(copiedLogoReference);
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _saving = false;
        _saveError = _isEditing
            ? 'Não foi possível atualizar o orçamento.'
            : 'Não foi possível salvar o orçamento.';
      });
    }
  }

  /// Salva a revisão dos DADOS DO EVENTO de um orçamento aprovado.
  ///
  /// O orçamento proposto é DERIVADO do atual (`current.copyWith`), nunca
  /// montado do zero a partir do formulário: assim itens, valores, desconto,
  /// frete, condições de pagamento, snapshots, `approvedAt`, `revision` e
  /// histórico chegam ao domínio fisicamente idênticos — o formulário não tem
  /// como sobrescrevê-los, mesmo que a UI falhe em desabilitar um campo.
  Future<void> _saveEventRevision() async {
    final current = ref.read(quotesProvider.notifier).findById(widget.quoteId!);
    if (current == null) {
      setState(() {
        _saveError = 'Orçamento não encontrado.';
      });
      return;
    }

    if (_guestCountError != null) {
      setState(() {
        _saveError = _guestCountError;
      });
      return;
    }

    // Data final anterior à inicial é recusada antes de qualquer gravação —
    // mesma postura do erro de convidados: nada é persistido.
    final endDateError = QuoteFormValidators.validateEventEndDate(
      _eventDate,
      _eventEndDate,
    );
    if (endDateError != null) {
      setState(() {
        _eventEndDateError = endDateError;
        _saveError = endDateError;
      });
      return;
    }

    setState(() {
      _saving = true;
      _saveError = null;
      _revisionNotice = null;
    });

    final proposed = current.copyWith(
      eventSnapshot: _buildRevisionEventSnapshot(current),
    );

    final result = await ref
        .read(quotesProvider.notifier)
        .reviseEventData(proposed);

    if (!mounted) {
      return;
    }

    switch (result.status) {
      case QuoteEventRevisionStatus.success:
        setState(() {
          _formSaved = true;
          _isDirty = false;
          _saving = false;
        });
        context.pop(true);
      case QuoteEventRevisionStatus.noChanges:
        setState(() {
          _saving = false;
          _revisionNotice = 'Nenhuma alteração nos dados do evento.';
        });
      case QuoteEventRevisionStatus.blocked:
      case QuoteEventRevisionStatus.notApproved:
      case QuoteEventRevisionStatus.persistenceFailed:
        setState(() {
          _saving = false;
          _saveError = result.errorMessage;
        });
    }
  }

  /// Dias civis abrangidos pelo evento, na ordem.
  ///
  /// Sai de um snapshot descartável — sem modo e sem linhas — para reaproveitar
  /// a MESMA enumeração do modelo (`coveredCivilDates`) em vez de repetir aqui a
  /// aritmética de datas. É também o que evita a circularidade: o snapshot que
  /// interessa à tela ainda não existe quando os dias precisam ser conhecidos.
  List<DateTime> get _coveredEventDays => QuoteEventSnapshot(
    date: _eventDate,
    endDate: _normalizedEventEndDate(),
  ).coveredCivilDates();

  QuoteEventSnapshot _buildEventSnapshot() {
    final guestCountText = _guestCountController.text.trim();
    final guestCount = guestCountText.isEmpty
        ? null
        : int.tryParse(guestCountText);

    // A forma temporal é normalizada aqui: evento de um dia grava contínuo e
    // nenhuma linha, e o modo por dia só sai quando há mais de um dia — o que
    // mantém todo registro anterior à v36 exatamente como estava.
    final dayTimesValues = _dayTimesDraft.toSnapshotValues(
      coveredDays: _coveredEventDays,
    );

    return QuoteEventSnapshot(
      name: _optionalText(_eventNameController.text),
      type: _optionalText(_eventTypeController.text),
      date: _eventDate,
      // Data final só é gravada quando difere da inicial: assim um evento de um
      // único dia continua sendo gravado exatamente como antes da v34
      // (`endDate = null`), e nenhum registro ganha faixa por acidente.
      endDate: _normalizedEventEndDate(),
      startTime: QuoteTimeFormatter.formatOptional(_startTime),
      endTime: QuoteTimeFormatter.formatOptional(_endTime),
      dayTimesMode: dayTimesValues.mode,
      dayTimes: dayTimesValues.dayTimes,
      venueName: _optionalText(_eventVenueController.text),
      addressSummary: _optionalText(_eventAddressController.text),
      guestCount: guestCount,
      honoreeName: _optionalText(_eventHonoreeNameController.text),
    );
  }

  /// Data final normalizada: `null` quando ausente ou quando cai no MESMO dia
  /// da data inicial. Isso mantém a regra de exibição (faixa só em multi-dia)
  /// alinhada com o dado persistido — não existe "faixa de um dia só".
  DateTime? _normalizedEventEndDate() {
    final start = _eventDate;
    final end = _eventEndDate;
    if (start == null || end == null) {
      return end;
    }
    return QuoteDateFormatter.isSameDay(start, end) ? null : end;
  }

  /// Snapshot do evento para a REVISÃO de um orçamento aprovado.
  ///
  /// Data e horário vêm do orçamento atual, nunca do formulário: mesmo que a
  /// UI falhasse em travar os campos, o dado enviado ao domínio continuaria
  /// sem alteração temporal. O serviço de revisão tem o mesmo bloqueio do lado
  /// dele — a duplicação é intencional, é defesa em profundidade.
  QuoteEventSnapshot _buildRevisionEventSnapshot(Quote current) {
    final proposed = _buildEventSnapshot();
    final frozen = current.eventSnapshot;
    return proposed.copyWith(
      date: frozen.date,
      clearDate: frozen.date == null,
      endDate: frozen.endDate,
      clearEndDate: frozen.endDate == null,
      startTime: frozen.startTime,
      clearStartTime: frozen.startTime == null,
      endTime: frozen.endTime,
      clearEndTime: frozen.endTime == null,
      // Horários por dia também são temporais: a tela não os oferece em revisão,
      // e o snapshot é congelado de novo aqui para que nem um erro de UI consiga
      // alterar agenda, equipe ou equipamentos por essa via.
      dayTimesMode: frozen.dayTimesMode,
      clearDayTimesMode: frozen.dayTimesMode == null,
      dayTimes: frozen.dayTimes,
      clearDayTimes: frozen.dayTimes.isEmpty,
    );
  }

  String? _optionalText(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(clientsProvider);
    ref.watch(catalogProvider);

    if (_isEditing) {
      final quote = ref.read(quotesProvider.notifier).findById(widget.quoteId!);
      if (quote == null) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Voltar',
              onPressed: _saving ? null : _handleBack,
            ),
            title: Text(
              'Editar orçamento',
              style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
            ),
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.white,
            elevation: 0,
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Orçamento não encontrado',
                style: AppTextStyles.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      }

      if (!_editMode.isEditable) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Voltar',
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                }
              },
            ),
            title: Text(
              'Editar orçamento',
              style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
            ),
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.white,
            elevation: 0,
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Este orçamento não pode ser editado no estado atual. '
                'Orçamentos aprovados permitem apenas a revisão dos dados '
                'do evento.',
                style: AppTextStyles.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      }
    }

    final selectedClient = _selectedClient;
    final summary = _summary;
    final pageTitle = switch (_editMode) {
      QuoteEditMode.eventRevision => 'Revisar dados do evento',
      QuoteEditMode.draftEdit => 'Editar orçamento',
      QuoteEditMode.creation => 'Novo orçamento',
      QuoteEditMode.locked => 'Editar orçamento',
    };

    final quoteClockNow = ref.read(quoteClockProvider)();
    final validUntilFirstDate = DateTime(quoteClockNow.year - 1);
    final validUntilLastDate = DateTime(quoteClockNow.year + 5);
    final validUntilInitialPickerDate = QuoteDateFormatter.addDays(
      quoteClockNow,
      7,
    );

    final eventDateNow = DateTime.now();
    final eventDateFirstDate = DateTime(eventDateNow.year - 1);
    final eventDateLastDate = DateTime(eventDateNow.year + 5);

    return PopScope(
      canPop: _canPopWithoutDialog,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        await _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Voltar',
            onPressed: _saving ? null : _handleBack,
          ),
          title: Text(
            pageTitle,
            style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
          ),
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.white,
          elevation: 0,
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              key: const Key('quote_form_scroll'),
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_isEditing) ...[
                          QuoteCompanyProfileBanner(
                            profile: ref.watch(companyProfileProvider),
                            onConfigureCompany: () {
                              context.push(AppRoutes.settingsCompany);
                            },
                          ),
                          const SizedBox(height: _fieldSpacing),
                        ],
                        if (_isRevisionMode) ...[
                          const QuoteEventRevisionBanner(),
                          const SizedBox(height: _fieldSpacing),
                        ],
                        if (!_isRevisionMode)
                          _buildClientSection(selectedClient),
                        if (!_isRevisionMode)
                          const SizedBox(height: _fieldSpacing),
                        QuoteEventSection(
                          nameController: _eventNameController,
                          typeController: _eventTypeController,
                          honoreeNameController: _eventHonoreeNameController,
                          eventDate: _eventDate,
                          eventDateFirstDate: eventDateFirstDate,
                          eventDateLastDate: eventDateLastDate,
                          eventDateInitialPickerDate: eventDateNow,
                          eventEndDate: _eventEndDate,
                          eventEndDateError: _eventEndDateError,
                          onEventEndDateChanged: _onEventEndDateChanged,
                          startTimeController: _eventStartTimeController,
                          endTimeController: _eventEndTimeController,
                          venueNameController: _eventVenueController,
                          addressController: _eventAddressController,
                          guestCountController: _guestCountController,
                          guestCountError: _guestCountError,
                          onEventDateChanged: _onEventDateChanged,
                          onPickStartTime: _pickStartTime,
                          onClearStartTime: _clearStartTime,
                          onPickEndTime: _pickEndTime,
                          onClearEndTime: _clearEndTime,
                          onGuestCountChanged: (_) {
                            setState(() {
                              _guestCountError =
                                  QuoteFormValidators.validateGuestCount(
                                    _guestCountController.text,
                                  );
                            });
                            _markDirty();
                          },
                          dayTimesSection: QuoteEventDayTimesEditor(
                            days: _coveredEventDays,
                            draft: _dayTimesDraft,
                            defaultStartText: _eventStartTimeController.text,
                            defaultEndText: _eventEndTimeController.text,
                            enabled: !_isRevisionMode,
                            onDraftChanged: (draft) {
                              setState(() {
                                _dayTimesDraft = draft;
                              });
                              _markDirty();
                            },
                          ),
                          revisionMode: _isRevisionMode,
                        ),
                        const SizedBox(height: _fieldSpacing),
                        if (!_isRevisionMode) ...[
                          _buildItemsSection(),
                          const SizedBox(height: _fieldSpacing),
                          ..._lines.map((draft) {
                            final calculation = QuoteFormState.calculateLine(
                              draft,
                            );
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: QuoteLineEditor(
                                draft: draft,
                                quantityController:
                                    _quantityControllers[draft.draftId]!,
                                priceController:
                                    _priceControllers[draft.draftId]!,
                                calculation: calculation,
                                onQuantityChanged: (value) {
                                  _syncLineText(
                                    draft.draftId,
                                    quantityText: value,
                                  );
                                },
                                onPriceChanged: (value) {
                                  _syncLineText(
                                    draft.draftId,
                                    priceText: value,
                                  );
                                },
                                onRemove: () => _removeLine(draft.draftId),
                                catalogWarning: _catalogWarningForLine(draft),
                              ),
                            );
                          }),
                          const SizedBox(height: _fieldSpacing),
                        ] else ...[
                          QuoteEventRevisionLockedCommercialNotice(),
                          const SizedBox(height: _fieldSpacing),
                          QuoteFinancialSummary(summary: summary),
                          const SizedBox(height: _fieldSpacing),
                        ],
                        if (!_isRevisionMode) ...[
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Desconto e frete',
                                  style: AppTextStyles.titleMedium,
                                ),
                                const SizedBox(height: 16),
                                AppTextField(
                                  key: const Key('quote_discount_field'),
                                  label: 'Desconto (R\$)',
                                  controller: _discountController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    BrazilianCurrencyInputFormatter(),
                                  ],
                                  onChanged: (_) => _markDirty(),
                                ),
                                const SizedBox(height: 16),
                                AppTextField(
                                  key: const Key('quote_freight_field'),
                                  label: 'Frete (R\$)',
                                  controller: _freightController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    BrazilianCurrencyInputFormatter(),
                                  ],
                                  onChanged: (_) => _markDirty(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: _fieldSpacing),
                          QuoteFinancialSummary(summary: summary),
                          const SizedBox(height: _fieldSpacing),
                          QuoteValidityNotesSection(
                            validUntil: _validUntil,
                            validUntilError: _validUntilError,
                            validUntilFirstDate: validUntilFirstDate,
                            validUntilLastDate: validUntilLastDate,
                            validUntilInitialPickerDate:
                                validUntilInitialPickerDate,
                            notesController: _notesController,
                            internalNotesController: _internalNotesController,
                            guaranteesController: _guaranteesController,
                            onValidUntilChanged: _onValidUntilChanged,
                          ),
                        ],
                        if (_revisionNotice != null) ...[
                          const SizedBox(height: _fieldSpacing),
                          QuoteEventRevisionNoChangesNotice(
                            message: _revisionNotice!,
                          ),
                        ],
                        if (_saveError != null) ...[
                          const SizedBox(height: _fieldSpacing),
                          Text(
                            _saveError!,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 32),
                        if (_isRevisionMode)
                          SecondaryButton(
                            key: const Key('quote_save_button'),
                            label: 'Salvar correção',
                            onPressed: _saving ? null : () => _save(),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final saveButton = SecondaryButton(
                                key: const Key('quote_save_button'),
                                label: _isEditing
                                    ? 'Salvar alterações'
                                    : 'Salvar rascunho',
                                onPressed: _saving ? null : () => _save(),
                              );
                              final saveAndGeneratePdfButton = PrimaryButton(
                                key: const Key(
                                  'quote_save_and_generate_pdf_button',
                                ),
                                label: 'Salvar e gerar PDF',
                                onPressed: _saving
                                    ? null
                                    : () => _save(openPdfAfterSave: true),
                              );

                              if (constraints.maxWidth < 520) {
                                return Column(
                                  children: [
                                    saveButton,
                                    const SizedBox(height: 12),
                                    saveAndGeneratePdfButton,
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(child: saveButton),
                                  const SizedBox(width: 12),
                                  Expanded(child: saveAndGeneratePdfButton),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildClientSection(Client? selectedClient) {
    return AppCard(
      key: const Key('quote_client_section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Cliente', style: AppTextStyles.titleMedium),
          const SizedBox(height: 16),
          if (selectedClient != null) ...[
            Text(
              selectedClient.tradeName?.trim().isNotEmpty == true
                  ? selectedClient.tradeName!.trim()
                  : selectedClient.name,
              style: AppTextStyles.titleSmall,
            ),
            if (selectedClient.tradeName?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 4),
              Text(selectedClient.name, style: AppTextStyles.bodyMedium),
            ],
            const SizedBox(height: 4),
            Text(
              selectedClient.type.label,
              style: AppTextStyles.caption.copyWith(color: AppColors.primary),
            ),
            if (ClientDisplayFormatter.formatPrimaryContact(selectedClient) !=
                null) ...[
              const SizedBox(height: 4),
              Text(
                ClientDisplayFormatter.formatPrimaryContact(selectedClient)!,
                style: AppTextStyles.bodyMedium,
              ),
            ],
            const SizedBox(height: 16),
          ],
          OutlinedButton(
            key: const Key('quote_select_client_button'),
            onPressed: _openClientSelector,
            child: Text(
              selectedClient == null ? 'Selecionar cliente' : 'Alterar cliente',
            ),
          ),
          if (_clientError != null) ...[
            const SizedBox(height: 8),
            Text(
              _clientError!,
              style: AppTextStyles.caption.copyWith(color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsSection() {
    return AppCard(
      key: const Key('quote_items_section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Itens do catálogo', style: AppTextStyles.titleMedium),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('quote_add_catalog_item_button'),
            onPressed: _openCatalogSelector,
            child: const Text('Adicionar item do catálogo'),
          ),
          if (_linesError != null) ...[
            const SizedBox(height: 8),
            Text(
              _linesError!,
              style: AppTextStyles.caption.copyWith(color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }
}
