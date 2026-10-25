import 'agenda_occupancy.dart';

/// Natureza de um compromisso da agenda.
///
/// A agenda tem duas entidades: um evento vindo de orçamento (somente leitura,
/// cor derivada do status do orçamento) e este registro independente. Dentro
/// deste registro, [event] e [block] são **coisas diferentes**:
///
/// * [event] — evento real (casamento, show, inauguração) que existe por si,
///   sem orçamento, cliente formal ou contrato. É o compromisso de trabalho.
/// * [block] — bloqueio de disponibilidade (folga, montagem, viagem, uso
///   pessoal). Não é evento: apenas diz "este período está tomado".
///
/// A separação é persistida (`agenda_blocks.kind`, v37) e nunca inferida do
/// título: converter um no outro é ação explícita do usuário.
enum AgendaBlockKind { event, block }

class AgendaBlock {
  const AgendaBlock({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.createdAt,
    required this.updatedAt,
    this.notes,
    this.scope = AgendaOccupancyScope.commercial,
    this.kind = AgendaBlockKind.block,
  });

  final String id;
  final String title;
  final String? notes;
  final DateTime start;
  final DateTime end;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Escopo do compromisso (OPERAÇÃO x LIFE). Default [commercial] preserva
  /// o comportamento legado: registros sem escopo são tratados como comerciais.
  final AgendaOccupancyScope scope;

  /// Natureza do compromisso. Default [AgendaBlockKind.block] preserva o
  /// comportamento legado: tudo que existia antes da v37 era lido como bloqueio.
  final AgendaBlockKind kind;

  bool get isEvent => kind == AgendaBlockKind.event;

  AgendaBlock copyWith({
    String? id,
    String? title,
    DateTime? start,
    DateTime? end,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? notes,
    AgendaOccupancyScope? scope,
    AgendaBlockKind? kind,
    bool clearNotes = false,
  }) {
    return AgendaBlock(
      id: id ?? this.id,
      title: title ?? this.title,
      start: start ?? this.start,
      end: end ?? this.end,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      notes: clearNotes ? null : (notes ?? this.notes),
      scope: scope ?? this.scope,
      kind: kind ?? this.kind,
    );
  }
}
