import 'operational_lot_status.dart';

/// Root entity of the LOTE OPERACIONAL feature.
///
/// An [OperationalLot] is an operational photograph of what will be executed
/// for a quote/event: it references the quote, snapshots the header fields
/// (event/client/date/venue) at creation time and drives the operational flow
/// (preparation → separation → departure → return → closing).
///
/// The quote is the source of truth; the lot never mutates the quote.
class OperationalLot {
  const OperationalLot({
    required this.id,
    required this.quoteId,
    required this.number,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.eventName,
    this.clientName,
    this.eventDate,
    this.eventEndDate,
    this.venueName,
    this.responsibleTeamMemberId,
    this.notes,
    this.finalizedAt,
    this.cancelledAt,
  });

  final String id;

  /// Quote that originated this lot (FK `Quotes.id`). RESTRICT on delete.
  final String quoteId;

  /// Sequential number in the `LOT-YYYY-NNNN` shape.
  final String number;

  final OperationalLotStatus status;

  /// Header snapshot — copied from the quote at creation time.
  final String? eventName;
  final String? clientName;
  final DateTime? eventDate;

  /// Data civil em que o evento termina, congelada na criação (v35).
  ///
  /// Nula em todo lote anterior à v35 e em todo evento de um dia — a exibição
  /// trata `null` como "uma única data", então o comportamento anterior é
  /// preservado. Só é preenchida quando o orçamento de origem tinha
  /// `eventSnapshot.endDate`, ou seja, quando o evento termina em dia
  /// diferente do inicial.
  final DateTime? eventEndDate;
  final String? venueName;

  /// Team member responsible for the operation (FK `TeamMembers.id`).
  final String? responsibleTeamMemberId;

  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? finalizedAt;
  final DateTime? cancelledAt;

  bool get isFinalized => status == OperationalLotStatus.finalized;
  bool get isCancelled => status == OperationalLotStatus.cancelled;

  /// Terminal statuses are read-only.
  bool get isLocked => isFinalized || isCancelled;

  /// A lot is operable only before it is finalized/cancelled.
  bool get isOperable => !isLocked;

  OperationalLot copyWith({
    String? id,
    String? quoteId,
    String? number,
    OperationalLotStatus? status,
    String? eventName,
    String? clientName,
    DateTime? eventDate,
    DateTime? eventEndDate,
    String? venueName,
    String? responsibleTeamMemberId,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? finalizedAt,
    DateTime? cancelledAt,
    bool clearEventName = false,
    bool clearClientName = false,
    bool clearEventDate = false,
    bool clearEventEndDate = false,
    bool clearVenueName = false,
    bool clearResponsibleTeamMemberId = false,
    bool clearNotes = false,
    bool clearFinalizedAt = false,
    bool clearCancelledAt = false,
  }) {
    return OperationalLot(
      id: id ?? this.id,
      quoteId: quoteId ?? this.quoteId,
      number: number ?? this.number,
      status: status ?? this.status,
      eventName: clearEventName ? null : (eventName ?? this.eventName),
      clientName: clearClientName ? null : (clientName ?? this.clientName),
      eventDate: clearEventDate ? null : (eventDate ?? this.eventDate),
      eventEndDate: clearEventEndDate
          ? null
          : (eventEndDate ?? this.eventEndDate),
      venueName: clearVenueName ? null : (venueName ?? this.venueName),
      responsibleTeamMemberId: clearResponsibleTeamMemberId
          ? null
          : (responsibleTeamMemberId ?? this.responsibleTeamMemberId),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      finalizedAt: clearFinalizedAt ? null : (finalizedAt ?? this.finalizedAt),
      cancelledAt: clearCancelledAt ? null : (cancelledAt ?? this.cancelledAt),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is OperationalLot &&
            other.id == id &&
            other.quoteId == quoteId &&
            other.number == number &&
            other.status == status &&
            other.eventName == eventName &&
            other.clientName == clientName &&
            other.eventDate == eventDate &&
            other.eventEndDate == eventEndDate &&
            other.venueName == venueName &&
            other.responsibleTeamMemberId == responsibleTeamMemberId &&
            other.notes == notes &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt &&
            other.finalizedAt == finalizedAt &&
            other.cancelledAt == cancelledAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    quoteId,
    number,
    status,
    eventName,
    clientName,
    eventDate,
    eventEndDate,
    venueName,
    responsibleTeamMemberId,
    notes,
    createdAt,
    updatedAt,
    finalizedAt,
    cancelledAt,
  );
}
