import '../models/financial_activity_item.dart';
import '../models/financial_entry.dart';
import '../models/financial_flow_kind.dart';

/// Builds the "Últimas atividades" feed strictly from real financial entries.
///
/// Each row is a fact already persisted on an entry:
/// * `createdAt` — the entry was registered;
/// * `paidAt` — the entry was settled;
/// * `reversesEntryId` — the entry is a compensatory reversal (estorno).
///
/// Nothing is synthesized: an entry without `paidAt` contributes no settlement
/// row, and an empty entry list yields an empty feed.
abstract class FinancialActivityBuilder {
  static List<FinancialActivityItem> build(
    List<FinancialEntry> entries, {
    int limit = 4,
  }) {
    final items = <FinancialActivityItem>[];

    for (final entry in entries) {
      final isReversal = entry.reversesEntryId != null;
      items.add(
        FinancialActivityItem(
          id: '${entry.id}-registered',
          kind: isReversal
              ? FinancialActivityKind.reversed
              : FinancialActivityKind.registered,
          title: isReversal
              ? 'Estorno registrado'
              : 'Lançamento registrado',
          subtitle: _subtitleFor(entry),
          occurredAt: entry.createdAt,
          entryId: entry.id,
        ),
      );

      final paidAt = entry.paidAt;
      if (paidAt != null) {
        items.add(
          FinancialActivityItem(
            id: '${entry.id}-settled',
            kind: FinancialActivityKind.settled,
            title: isReversal ? 'Estorno quitado' : 'Lançamento quitado',
            subtitle: _subtitleFor(entry),
            occurredAt: paidAt,
            entryId: entry.id,
          ),
        );
      }
    }

    items.sort((a, b) {
      final byDate = b.occurredAt.compareTo(a.occurredAt);
      if (byDate != 0) {
        return byDate;
      }
      // Stable tie-break so the order does not jitter between rebuilds.
      return a.id.compareTo(b.id);
    });

    return items.take(limit).toList(growable: false);
  }

  static String _subtitleFor(FinancialEntry entry) {
    final description = entry.description.trim();
    final flow = entry.kind.label;
    if (description.isEmpty) {
      return flow;
    }
    return '$description · $flow';
  }
}
