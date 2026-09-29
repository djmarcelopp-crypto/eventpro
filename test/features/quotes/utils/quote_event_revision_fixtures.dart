import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_revision_change.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';

import '../quotes_test_helpers.dart';

/// Fixtures do fluxo de revisão pós-aprovação dos DADOS DO EVENTO (CP-D1).
///
/// O ponto central é que [approvedQuote] devolve um orçamento genuinamente
/// aprovado (status `approved`, `approvedAt` preenchido, `revision` definido),
/// porque é exatamente esse estado que a revisão precisa respeitar.
Quote approvedQuote({
  String id = 'quote-rev-1',
  String number = 'ORC-2026-0001',
  QuoteStatus status = QuoteStatus.approved,
  QuoteEventSnapshot event = const QuoteEventSnapshot(
    name: 'Festa de 15 anos',
    type: 'Social',
    venueName: 'Salão Principal',
    addressSummary: 'Rua das Flores, 100',
    guestCount: 100,
    honoreeName: 'Ana',
  ),
  List<QuoteLineItem>? items,
  int revision = 1,
  List<QuoteRevisionChange> revisionChanges = const [],
  String? paymentTerms = 'Entrada 30% + saldo no dia',
  String? guarantees,
  DateTime? approvedAt,
}) {
  final created = DateTime(2026, 8, 1, 9, 0);
  return Quote(
    id: id,
    number: number,
    status: status,
    clientSnapshot: QuoteClientSnapshot.fromClient(sampleClient()),
    eventSnapshot: event,
    items: items ?? [sampleLineItem()],
    subtotalCents: 150_000,
    discountCents: 10_000,
    freightCents: 5_000,
    totalCents: 145_000,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: QuoteStatus.sent,
        newStatus: QuoteStatus.approved,
        changedAt: approvedAt ?? DateTime(2026, 8, 10, 14, 0),
      ),
    ],
    companySnapshot: sampleCompanySnapshot(),
    revision: revision,
    paymentTerms: paymentTerms,
    guarantees: guarantees,
    revisionChanges: revisionChanges,
    createdAt: created,
    updatedAt: created,
    approvedAt: approvedAt ?? DateTime(2026, 8, 10, 14, 0),
  );
}

/// Gerador determinístico de ids, para que as asserções não dependam de UUID.
String Function() sequentialRevisionIds({String prefix = 'rev'}) {
  var counter = 0;
  return () {
    counter += 1;
    return '$prefix-$counter';
  };
}
