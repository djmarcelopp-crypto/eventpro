import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import 'agenda_block_feedback.dart';
import 'models/agenda_block.dart';
import 'models/agenda_occupancy.dart';
import 'providers/agenda_block_clock_provider.dart';
import 'providers/agenda_blocks_provider.dart';
import 'utils/agenda_block_validator.dart';
import 'utils/agenda_occupancy_presenter.dart';

/// Resultado da CRIAÇÃO devolvido à Agenda pelo formulário.
///
///   • [start]  → data do compromisso criado (a Agenda foca esse dia);
///   • [scope]  → escopo salvo (a Agenda garante que ele esteja VISÍVEL: com a
///                tela em OPERAÇÃO um compromisso LIFE ficaria oculto, e o
///                usuário veria a criação "não funcionar").
typedef AgendaBlockCreationResult = ({DateTime start, AgendaOccupancyScope scope});

class NewAgendaBlockScreen extends ConsumerStatefulWidget {
  const NewAgendaBlockScreen({super.key, this.blockId, this.duplicateSource});

  final String? blockId;

  /// PLAY FINAL v1.2 §2 — DUPLICAR: quando presente, a tela abre em modo de
  /// criação (novo registro) com os campos preenchidos a partir de um
  /// compromisso de origem, permitindo ajustar data/horário/local/obs.
  final AgendaBlock? duplicateSource;

  @override
  ConsumerState<NewAgendaBlockScreen> createState() =>
      _NewAgendaBlockScreenState();
}

class _NewAgendaBlockScreenState extends ConsumerState<NewAgendaBlockScreen> {
  static const _maxContentWidth = 720.0;
  static const _fieldSpacing = 16.0;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _startController = TextEditingController();
  final _endController = TextEditingController();

  DateTime? _start;
  DateTime? _end;
  String? _endAfterStartError;
  bool _initializedForEdit = false;
  bool _isSaving = false;

  /// OPERAÇÃO (commercial) x LIFE (personal) — definido na criação/edição.
  AgendaOccupancyScope _scope = AgendaOccupancyScope.commercial;

  /// Evento real x bloqueio de disponibilidade. Persistido no registro e nunca
  /// inferido: é o que decide o rótulo da tela, a cor na agenda e o formulário
  /// apresentado. Default [AgendaBlockKind.block] mantém o fluxo histórico.
  AgendaBlockKind _kind = AgendaBlockKind.block;

  bool get _isEditing => widget.blockId != null;

  bool get _isEvent => _kind == AgendaBlockKind.event;

  /// Título da tela derivado do TIPO do registro — um evento nunca é
  /// apresentado como "bloqueio" só porque compartilha a mesma tabela.
  String get _screenTitle {
    if (_isEditing) {
      return _isEvent ? 'Editar evento' : 'Editar bloqueio';
    }
    return _isEvent ? 'Novo evento' : 'Novo bloqueio';
  }

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _initializeForEditIfNeeded();
      });
    }
    if (!_isEditing && widget.duplicateSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _initializeForDuplicate();
      });
    }
  }

  bool _duplicateInitialized = false;

  void _initializeForDuplicate() {
    if (_duplicateInitialized || widget.duplicateSource == null) {
      return;
    }
    final src = widget.duplicateSource!;
    setState(() {
      _titleController.text = src.title;
      _notesController.text = src.notes ?? '';
      _start = src.start;
      _end = src.end;
      _scope = src.scope;
      _kind = src.kind;
      _startController.text = AgendaDateFormatter.formatDateTime(src.start);
      _endController.text = AgendaDateFormatter.formatDateTime(src.end);
      _duplicateInitialized = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initializeForEditIfNeeded();
  }

  void _initializeForEditIfNeeded() {
    if (!_isEditing || _initializedForEdit) {
      return;
    }

    final block = ref
        .read(agendaBlocksProvider.notifier)
        .findById(widget.blockId!);
    if (block == null) {
      return;
    }

    setState(() {
      _titleController.text = block.title;
      _notesController.text = block.notes ?? '';
      _start = block.start;
      _end = block.end;
      _scope = block.scope;
      _kind = block.kind;
      _startController.text = AgendaDateFormatter.formatDateTime(block.start);
      _endController.text = AgendaDateFormatter.formatDateTime(block.end);
      _initializedForEdit = true;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  /// Relógio da Agenda (injetável nos testes). O formulário usa a MESMA fonte
  /// de "agora" do resto da Agenda: sem isso, a data/hora sugerida pelo
  /// formulário poderia divergir do dia em foco (e o teste ficaria dependente
  /// da hora real em que a suíte roda).
  DateTime _now() => ref.read(agendaBlockClockProvider)();

  DateTime get _defaultBaseForStart => _start ?? _now();

  DateTime get _defaultBaseForEnd =>
      _end ??
      _start?.add(const Duration(hours: 2)) ??
      _now().add(const Duration(hours: 2));

  Future<void> _pickStart() => _pickDateTime(isStart: true);

  Future<void> _pickEnd() => _pickDateTime(isStart: false);

  Future<void> _pickDateTime({required bool isStart}) async {
    final base = isStart ? _defaultBaseForStart : _defaultBaseForEnd;

    final pickedDate = await showDatePicker(
      context: context,
      locale: const Locale('pt', 'BR'),
      initialDate: base,
      firstDate: DateTime(base.year - 5),
      lastDate: DateTime(base.year + 5),
    );
    if (pickedDate == null || !mounted) {
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    if (pickedTime == null || !mounted) {
      return;
    }

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    setState(() {
      if (isStart) {
        _start = combined;
        _startController.text = AgendaDateFormatter.formatDateTime(combined);
      } else {
        _end = combined;
        _endController.text = AgendaDateFormatter.formatDateTime(combined);
      }
      _endAfterStartError = null;
    });
  }

  Future<void> _onSave() async {
    if (_isSaving) {
      return;
    }

    final formValid = _formKey.currentState?.validate() ?? false;
    final endAfterStartError =
        (_start != null && _end != null && !_end!.isAfter(_start!))
        ? AgendaBlockValidator.endAfterStartError
        : null;

    setState(() {
      _endAfterStartError = endAfterStartError;
    });

    if (!formValid || endAfterStartError != null) {
      return;
    }

    setState(() => _isSaving = true);

    try {
      final notes = _notesController.text.trim();
      final title = _titleController.text.trim();
      bool saved;

      if (_isEditing) {
        final existing = ref
            .read(agendaBlocksProvider.notifier)
            .findById(widget.blockId!);
        if (existing == null) {
          saved = false;
        } else {
          final updated = existing.copyWith(
            title: title,
            start: _start,
            end: _end,
            notes: notes.isEmpty ? null : notes,
            scope: _scope,
            kind: _kind,
            clearNotes: notes.isEmpty,
          );
          saved = await ref
              .read(agendaBlocksProvider.notifier)
              .updateBlock(updated);
        }
      } else {
        final now = _now();
        final draft = AgendaBlock(
          id: '',
          title: title,
          notes: notes.isEmpty ? null : notes,
          start: _start!,
          end: _end!,
          createdAt: now,
          updatedAt: now,
          scope: _scope,
          kind: _kind,
        );
        saved = await ref.read(agendaBlocksProvider.notifier).addBlock(draft);
      }

      if (!mounted) {
        return;
      }

      if (!saved) {
        AgendaBlockFeedbackPresenter.showErrorSnackBar(
          AgendaBlockErrorFeedback.save,
        );
        return;
      }

      if (_isEditing) {
        context.go(AppRoutes.agenda);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            AgendaBlockFeedbackPresenter.showSnackBar(
              AgendaBlockFeedback.updated,
            );
          });
        });
        return;
      }

      // PLAY CORREÇÃO §3 — retorna a DATA do novo compromisso (para a Agenda
      // focar imediatamente o dia correto) e o ESCOPO salvo (para a Agenda
      // garantir que o recém-criado esteja VISÍVEL: um compromisso LIFE fica
      // oculto enquanto a tela está em OPERAÇÃO — era esse o caso em que o
      // compromisso era gravado e o usuário não o via). Criação é sempre um
      // NOVO registro.
      context.pop((
        start: _start!,
        scope: _scope,
      ));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildKindSelector(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tipo', style: AppTextStyles.bodyMedium),
        const SizedBox(height: 8),
        SegmentedButton<AgendaBlockKind>(
          key: const Key('agenda_block_kind_selector'),
          segments: const [
            ButtonSegment(
              value: AgendaBlockKind.event,
              label: Text('Evento'),
              icon: Icon(Icons.celebration_outlined),
            ),
            ButtonSegment(
              value: AgendaBlockKind.block,
              label: Text('Bloqueio'),
              icon: Icon(Icons.lock_clock_outlined),
            ),
          ],
          selected: {_kind},
          onSelectionChanged: (selection) {
            setState(() => _kind = selection.first);
          },
          showSelectedIcon: false,
          style: const ButtonStyle(),
        ),
        const SizedBox(height: 6),
        Text(
          _isEvent
              ? 'Compromisso real de trabalho. Aparece como Evento e pode '
                    'existir sem orçamento, cliente ou contrato.'
              : 'Apenas reserva o período como indisponível. Não é um evento.',
          key: const Key('agenda_block_kind_helper'),
          style: AppTextStyles.caption.copyWith(color: AppColors.secondaryText),
        ),
      ],
    );
  }

  Widget _buildScopeSelector(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Escopo', style: AppTextStyles.bodyMedium),
        const SizedBox(height: 8),
        SegmentedButton<AgendaOccupancyScope>(
          key: const Key('agenda_block_scope_selector'),
          segments: const [
            ButtonSegment(
              value: AgendaOccupancyScope.commercial,
              label: Text('OPERAÇÃO'),
              icon: Icon(Icons.business_center_outlined),
            ),
            ButtonSegment(
              value: AgendaOccupancyScope.personal,
              label: Text('LIFE'),
              icon: Icon(Icons.person_outline),
            ),
          ],
          selected: {_scope},
          onSelectionChanged: (selection) {
            setState(() => _scope = selection.first);
          },
          showSelectedIcon: false,
          style: const ButtonStyle(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => context.pop(),
        ),
        title: Text(
          _screenTitle,
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            key: const Key('agenda_block_form_scroll'),
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildKindSelector(context),
                      const SizedBox(height: 20),
                      AppTextField(
                        key: const Key('agenda_block_title_field'),
                        label: 'Título',
                        hint: _isEvent
                            ? 'Ex.: Casamento, show, inauguração'
                            : 'Ex.: Montagem, viagem, folga',
                        controller: _titleController,
                        textInputAction: TextInputAction.next,
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? AgendaBlockValidator.titleRequiredError
                            : null,
                      ),
                      const SizedBox(height: _fieldSpacing),
                      AppTextField(
                        key: const Key('agenda_block_start_field'),
                        label: 'Início',
                        hint: 'Selecione data e hora',
                        controller: _startController,
                        readOnly: true,
                        onTap: _pickStart,
                        validator: (value) => (value == null || value.isEmpty)
                            ? AgendaBlockValidator.startRequiredError
                            : null,
                      ),
                      const SizedBox(height: _fieldSpacing),
                      AppTextField(
                        key: const Key('agenda_block_end_field'),
                        label: 'Fim',
                        hint: 'Selecione data e hora',
                        controller: _endController,
                        readOnly: true,
                        onTap: _pickEnd,
                        validator: (value) => (value == null || value.isEmpty)
                            ? AgendaBlockValidator.endRequiredError
                            : null,
                      ),
                      if (_endAfterStartError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _endAfterStartError!,
                          key: const Key('agenda_block_end_after_start_error'),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: _fieldSpacing),
                      AppTextField(
                        key: const Key('agenda_block_notes_field'),
                        label: 'Observações',
                        controller: _notesController,
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                      ),
                      const SizedBox(height: 20),
                      _buildScopeSelector(context),
                      const SizedBox(height: 32),
                      PrimaryButton(
                        key: const Key('agenda_block_save_button'),
                        label: 'Salvar',
                        isLoading: _isSaving,
                        onPressed: _onSave,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
