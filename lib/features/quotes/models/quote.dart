import 'quote_client_snapshot.dart';
import 'quote_company_snapshot.dart';
import 'quote_event_snapshot.dart';
import 'quote_line_item.dart';
import 'quote_revision_change.dart';
import 'quote_status.dart';
import 'quote_status_history_entry.dart';

class Quote {
  Quote({
    required this.id,
    required this.number,
    required this.status,
    required this.clientSnapshot,
    required this.eventSnapshot,
    required List<QuoteLineItem> items,
    required this.subtotalCents,
    required this.discountCents,
    required this.freightCents,
    required this.totalCents,
    required List<QuoteStatusHistoryEntry> statusHistory,
    this.validUntil,
    this.notes,
    this.internalNotes,
    this.guarantees,
    this.companySnapshot,
    this.revision = 1,
    this.responsibleName,
    this.paymentTerms,
    List<QuoteRevisionChange> revisionChanges = const [],
    required this.createdAt,
    required this.updatedAt,
    this.approvedAt,
  }) : items = List.unmodifiable(items),
       statusHistory = List.unmodifiable(statusHistory),
       revisionChanges = List.unmodifiable(revisionChanges);

  final String id;
  final String number;
  final QuoteStatus status;
  final QuoteClientSnapshot clientSnapshot;
  final QuoteEventSnapshot eventSnapshot;
  final List<QuoteLineItem> items;
  final int subtotalCents;
  final int discountCents;
  final int freightCents;
  final int totalCents;
  final List<QuoteStatusHistoryEntry> statusHistory;
  final DateTime? validUntil;
  final String? notes;
  final String? internalNotes;

  /// Garantias apresentadas ao cliente no PDF (v34). Texto livre por
  /// orçamento. Quando nulo/vazio, o PDF mantém os cards padrão de garantias.
  final String? guarantees;

  final QuoteCompanySnapshot? companySnapshot;

  /// Revision counter (FASE 3 — Orçamentos). Default 1; incrementado quando
  /// alterações pós-aprovação forem aceitas (fluxo futuro).
  final int revision;

  /// Nome do responsável pelo orçamento (FASE 3). Opcional.
  final String? responsibleName;

  /// Condições comerciais do orçamento (FASE 3). Opcional; independente das
  /// condições do snapshot da empresa.
  final String? paymentTerms;

  /// Alterações registradas após a aprovação (FASE 3 — fundação de dados).
  final List<QuoteRevisionChange> revisionChanges;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? approvedAt;

  bool get isApprovedForContract => status == QuoteStatus.approved;

  Quote copyWith({
    String? id,
    String? number,
    QuoteStatus? status,
    QuoteClientSnapshot? clientSnapshot,
    QuoteEventSnapshot? eventSnapshot,
    List<QuoteLineItem>? items,
    int? subtotalCents,
    int? discountCents,
    int? freightCents,
    int? totalCents,
    List<QuoteStatusHistoryEntry>? statusHistory,
    DateTime? validUntil,
    String? notes,
    String? internalNotes,
    String? guarantees,
    QuoteCompanySnapshot? companySnapshot,
    int? revision,
    String? responsibleName,
    String? paymentTerms,
    List<QuoteRevisionChange>? revisionChanges,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? approvedAt,
    bool clearValidUntil = false,
    bool clearNotes = false,
    bool clearInternalNotes = false,
    bool clearGuarantees = false,
    bool clearApprovedAt = false,
    bool clearResponsibleName = false,
    bool clearPaymentTerms = false,
  }) {
    return Quote(
      id: id ?? this.id,
      number: number ?? this.number,
      status: status ?? this.status,
      clientSnapshot: clientSnapshot ?? this.clientSnapshot,
      eventSnapshot: eventSnapshot ?? this.eventSnapshot,
      items: items ?? this.items,
      subtotalCents: subtotalCents ?? this.subtotalCents,
      discountCents: discountCents ?? this.discountCents,
      freightCents: freightCents ?? this.freightCents,
      totalCents: totalCents ?? this.totalCents,
      statusHistory: statusHistory ?? this.statusHistory,
      validUntil: clearValidUntil ? null : (validUntil ?? this.validUntil),
      notes: clearNotes ? null : (notes ?? this.notes),
      internalNotes: clearInternalNotes
          ? null
          : (internalNotes ?? this.internalNotes),
      guarantees: clearGuarantees ? null : (guarantees ?? this.guarantees),
      companySnapshot: companySnapshot ?? this.companySnapshot,
      revision: revision ?? this.revision,
      responsibleName: clearResponsibleName
          ? null
          : (responsibleName ?? this.responsibleName),
      paymentTerms: clearPaymentTerms
          ? null
          : (paymentTerms ?? this.paymentTerms),
      revisionChanges: revisionChanges ?? this.revisionChanges,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      approvedAt: clearApprovedAt ? null : (approvedAt ?? this.approvedAt),
    );
  }
}
