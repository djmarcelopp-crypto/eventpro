import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../models/agenda_quick_note.dart';
import '../providers/agenda_quick_notes_provider.dart';
import '../utils/agenda_occupancy_presenter.dart';

/// PLAY 024 §3/§4 — PAINEL DE DETALHES DO COMPROMISSO (bottom-sheet modal).
///
/// Exibe horário, local, observações, conflito, disponibilidade, responsável
/// e anexos — sem alterar o card fechado. Inclui a seção de NOTAS RÁPIDAS
/// (§4): lembre atos vinculados ao dia/compromisso, criáveis e marcáveis como
/// concluídos, exibidos apenas aqui.
class AgendaOccupancyDetailSheet extends ConsumerStatefulWidget {
  const AgendaOccupancyDetailSheet({
    super.key,
    required this.occupancy,
    required this.dayKey,
    this.observations,
    this.conflict = false,
    this.onEdit,
    this.onDuplicate,
    this.onDelete,
    this.onOpenQuote,
    this.onAddToMyAgenda,
    this.onViewConflict,
  });

  final AgendaOccupancy occupancy;

  /// Dia civil ISO `YYYY-MM-DD` — nota rRápida criada no painel é vinculada
  /// ao dia (e ao compromisso, quando houver `occupancy.id` estável).
  final String dayKey;

  final String? observations;

  /// True quando o compromisso está em conflito com outro no mesmo dia.
  final bool conflict;

  /// PLAY 024 v1.1 §3 — ações do cabeçalho do modal. Quando nulas (card de
  /// origem não-persistida/demonstrativo), o painel exibe aviso "somente
  /// leitura".
  final VoidCallback? onEdit;
  final VoidCallback? onDuplicate;
  final VoidCallback? onDelete;

  /// Evento real vindo de ORÇAMENTO (origem oficial persistida): somente
  /// leitura, mas abre a tela do orçamento vinculado. NUNCA é demonstração.
  final VoidCallback? onOpenQuote;

  /// PLAY 024 v1.1 §3 (PO) — quando o compromisso é demonstrativo (parte da
  /// MASTER), exibe "Este compromisso faz parte da demonstração do OPPER PRO."
  /// com o botão "[Duplicar para minha agenda]" — copia o exemplo como um BLOCO
  /// real persistido, sem alterar a MASTER.
  final VoidCallback? onAddToMyAgenda;

  /// PLAY 024 v1.1 §3 — abre o conflito: navega/expõe a sobreposição de
  /// horário (destaque no calendário/agenda).
  final VoidCallback? onViewConflict;

  @override
  ConsumerState<AgendaOccupancyDetailSheet> createState() =>
      _AgendaOccupancyDetailSheetState();
}

class _AgendaOccupancyDetailSheetState
    extends ConsumerState<AgendaOccupancyDetailSheet> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _addNote() async {
    final text = _noteController.text.trim();
    if (text.isEmpty) {
      return;
    }
    final saved = await ref
        .read(agendaQuickNotesProvider.notifier)
        .add(widget.dayKey, text: text, occupancyId: _anchorOccupancyId());
    if (!mounted) {
      return;
    }
    if (saved != null) {
      _noteController.clear();
    }
  }

  /// Id estável para vincular a nota ao compromisso, quando a ocupancy tem
  /// origem persistida. Ocupâncias de demonstração também possuem id estável.
  String? _anchorOccupancyId() => widget.occupancy.id;

  String _rangeLabel() {
    final s = widget.occupancy.start;
    final e = widget.occupancy.end;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(s.hour)}:${two(s.minute)} – ${two(e.hour)}:${two(e.minute)}';
  }

  String? _localLabel() {
    final venue = widget.occupancy.venue?.trim();
    final address = widget.occupancy.localAddress?.trim();
    final parts = <String>[
      if (venue != null && venue.isNotEmpty) venue,
      if (address != null && address.isNotEmpty) address,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final occupancy = widget.occupancy;
    final notesAsync = ref.watch(agendaQuickNotesProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _handle(),
              const SizedBox(height: 16),
              Text(
                occupancy.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AgendaProTokens.textPrimary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _rangeLabel(),
                style: const TextStyle(
                  fontSize: 13,
                  color: AgendaProTokens.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              // Estado verdadeiro do registro (Evento / Bloqueio / Confirmado /
              // Proposta) com a MESMA cor do card e da legenda.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: const Key('agenda_modal_kind_dot'),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: occupancy.kind.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    occupancy.kind.label,
                    key: const Key('agenda_modal_kind_label'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: occupancy.kind.color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildHeaderActions(),
              const SizedBox(height: 20),
              _section('Horário', _rangeLabel()),
              _section('Local', _localLabel() ?? 'Não definido'),
              _section(
                'Observações',
                widget.observations?.trim().isNotEmpty == true
                    ? widget.observations!.trim()
                    : 'Sem observações',
              ),
              _section(
                'Disponibilidade',
                widget.conflict
                    ? 'Conflito de horário'
                    : 'Disponível neste horário',
              ),
              _section('Responsável', 'Não definido'),
              _section('Anexos', 'Sem anexos'),
              if (widget.conflict) _conflictBanner(),
              const SizedBox(height: 20),
              _notesSection(notesAsync.value ?? const []),
            ],
          ),
        ),
      ),
    );
  }

  Widget _handle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AgendaProTokens.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _section(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AgendaProTokens.primaryAction,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: AgendaProTokens.textPrimary,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _conflictBanner() {
    final onView = widget.onViewConflict;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AgendaProTokens.statusConflict.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        border: Border.all(
          color: AgendaProTokens.statusConflict.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Este compromisso coincide com outro na sua agenda.',
            style: TextStyle(
              fontSize: 12.5,
              color: AgendaProTokens.statusConflict,
            ),
          ),
          if (onView != null) ...[
            const SizedBox(height: 8),
            // PLAY 024 v1.1 §3 — ação "Ver conflito" na barra de aviso.
            InkWell(
              key: const Key('agenda_conflict_view_button'),
              onTap: onView,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 14,
                      color: AgendaProTokens.primaryAction,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Ver conflito',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AgendaProTokens.primaryAction,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// PLAY 024 v1.1 §3 — cabeçalho de ações do modal. A ação depende da ORIGEM:
  ///   • BLOCO persistido → ✏️ Editar, 📋 Duplicar, 🗑 Excluir;
  ///   • ORÇAMENTO REAL → 🔗 "Abrir orçamento" (somente leitura, sem aviso de
  ///     demonstração — o evento é oficial e tem origem persistida);
  ///   • MASTER/DEMO → mensagem fixa do PO + "Duplicar para minha agenda".
  Widget _buildHeaderActions() {
    final canMutate =
        widget.onEdit != null &&
        widget.onDuplicate != null &&
        widget.onDelete != null;
    if (canMutate) {
      return Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _actionChip(
            key: const Key('agenda_modal_edit'),
            icon: Icons.edit_outlined,
            label: 'Editar',
            onTap: widget.onEdit!,
          ),
          _actionChip(
            key: const Key('agenda_modal_duplicate'),
            icon: Icons.copy_outlined,
            label: 'Duplicar',
            onTap: widget.onDuplicate!,
          ),
          _actionChip(
            key: const Key('agenda_modal_delete'),
            icon: Icons.delete_outline,
            label: 'Excluir',
            destructive: true,
            onTap: widget.onDelete!,
          ),
        ],
      );
    }

    // Evento real vindo de ORÇAMENTO: origem oficial persistida. Não é
    // demonstração e não é editável pela Agenda — oferece "Abrir orçamento".
    final onOpenQuote = widget.onOpenQuote;
    if (onOpenQuote != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _actionChip(
            key: const Key('agenda_modal_open_quote'),
            icon: Icons.receipt_long_outlined,
            label: 'Abrir orçamento',
            onTap: onOpenQuote,
            filled: true,
            stretch: true,
          ),
        ],
      );
    }

    final onAdd = widget.onAddToMyAgenda;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AgendaProTokens.primaryAction.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        border: Border.all(
          color: AgendaProTokens.primaryAction.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                size: 15,
                color: AgendaProTokens.primaryAction,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Este compromisso faz parte da demonstração do OPPER PRO.',
                  key: Key('agenda_demo_readonly_message'),
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AgendaProTokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (onAdd != null) ...[
            const SizedBox(height: 12),
            _actionChip(
              key: const Key('agenda_demo_copy_to_agenda'),
              icon: Icons.playlist_add,
              label: 'Duplicar para minha agenda',
              onTap: onAdd,
              filled: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _actionChip({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool destructive = false,
    bool filled = false,
    bool stretch = false,
  }) {
    final Color color;
    if (destructive) {
      color = AgendaProTokens.statusConflict;
    } else if (filled) {
      color = AgendaProTokens.primaryAction;
    } else {
      color = AgendaProTokens.textSecondary;
    }
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
      hoverColor: AgendaProTokens.primaryAction.withValues(alpha: 0.10),
      child: Container(
        width: stretch ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(
            color: filled
                ? AgendaProTokens.primaryAction.withValues(alpha: 0.6)
                : AgendaProTokens.border,
          ),
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
          color: filled
              ? AgendaProTokens.primaryAction.withValues(alpha: 0.14)
              : const Color(0xFF1C1C1C),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _notesSection(List<AgendaQuickNote> notes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'NOTAS RÁPIDAS',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AgendaProTokens.primaryAction,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('agenda_quick_note_field'),
                controller: _noteController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addNote(),
                style: const TextStyle(
                  fontSize: 13,
                  color: AgendaProTokens.textPrimary,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Adicionar nota rápida (ex.: abastecer)',
                  hintStyle: const TextStyle(
                    color: AgendaProTokens.textSecondary,
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: const Color(0xFF1C1C1C),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      AgendaProTokens.radiusMachine,
                    ),
                    borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('agenda_quick_note_add_button'),
              onPressed: _addNote,
              icon: const Icon(Icons.add, color: AgendaProTokens.primaryAction),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (notes.isEmpty)
          const Text(
            'Nenhuma nota rápida neste compromisso.',
            style: TextStyle(
              fontSize: 12.5,
              color: AgendaProTokens.textSecondary,
            ),
          )
        else
          ...notes.map(_noteTile),
      ],
    );
  }

  Widget _noteTile(AgendaQuickNote note) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          GestureDetector(
            key: Key('agenda_quick_note_done_${note.id}'),
            onTap: () {
              ref
                  .read(agendaQuickNotesProvider.notifier)
                  .setDone(note.id, !note.done);
            },
            child: Icon(
              note.done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: note.done
                  ? AgendaProTokens.primaryAction
                  : AgendaProTokens.textMuted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              note.noteText,
              style: TextStyle(
                fontSize: 13.5,
                color: note.done
                    ? AgendaProTokens.textMuted
                    : AgendaProTokens.textPrimary,
                decoration: note.done
                    ? TextDecoration.lineThrough
                    : TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Abre o painel de detalhes de um compromisso como bottom-sheet modal (§3).
Future<void> showAgendaOccupancyDetailSheet(
  BuildContext context, {
  required AgendaOccupancy occupancy,
  required String dayKey,
  String? observations,
  bool conflict = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AgendaProTokens.surface,
    builder: (_) => AgendaOccupancyDetailSheet(
      occupancy: occupancy,
      dayKey: dayKey,
      observations: observations,
      conflict: conflict,
    ),
  );
}
