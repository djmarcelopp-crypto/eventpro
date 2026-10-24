import 'package:eventpro/features/financial/models/financial_activity_item.dart';
import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/utils/financial_activity_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FinancialEntry entry({
    required String id,
    required DateTime createdAt,
    FinancialFlowKind kind = FinancialFlowKind.expense,
    FinancialEntryStatus status = FinancialEntryStatus.pending,
    DateTime? paidAt,
    String? reversesEntryId,
    String description = 'Aluguel do salão',
  }) {
    return FinancialEntry(
      id: id,
      kind: kind,
      description: description,
      amountCents: 10000,
      date: DateTime(2026, 10, 1),
      categoryId: 'cat-1',
      status: status,
      paidAt: paidAt,
      reversesEntryId: reversesEntryId,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  group('FinancialActivityBuilder', () {
    test('returns nothing when there are no entries', () {
      expect(FinancialActivityBuilder.build(const []), isEmpty);
    });

    test('a pending entry yields only a registration row', () {
      final items = FinancialActivityBuilder.build([
        entry(id: 'e1', createdAt: DateTime(2026, 10, 2, 9)),
      ]);

      expect(items, hasLength(1));
      expect(items.single.kind, FinancialActivityKind.registered);
      expect(items.single.title, 'Lançamento registrado');
      expect(items.single.entryId, 'e1');
      expect(items.single.occurredAt, DateTime(2026, 10, 2, 9));
    });

    test('a settled entry yields registration and settlement rows', () {
      final items = FinancialActivityBuilder.build([
        entry(
          id: 'e1',
          createdAt: DateTime(2026, 10, 2, 9),
          status: FinancialEntryStatus.paid,
          paidAt: DateTime(2026, 10, 4, 15, 30),
        ),
      ]);

      expect(items, hasLength(2));
      // Newest first.
      expect(items.first.kind, FinancialActivityKind.settled);
      expect(items.first.title, 'Lançamento quitado');
      expect(items.first.occurredAt, DateTime(2026, 10, 4, 15, 30));
      expect(items.last.kind, FinancialActivityKind.registered);
    });

    test('a reversal entry is labelled as an estorno', () {
      final items = FinancialActivityBuilder.build([
        entry(
          id: 'rev',
          createdAt: DateTime(2026, 10, 5, 8),
          reversesEntryId: 'original',
          kind: FinancialFlowKind.expense,
        ),
      ]);

      expect(items.single.kind, FinancialActivityKind.reversed);
      expect(items.single.title, 'Estorno registrado');
      expect(items.single.entryId, 'rev');
    });

    test('orders by occurrence and respects the limit', () {
      final items = FinancialActivityBuilder.build([
        entry(id: 'a', createdAt: DateTime(2026, 10, 1, 8)),
        entry(id: 'b', createdAt: DateTime(2026, 10, 3, 8)),
        entry(id: 'c', createdAt: DateTime(2026, 10, 2, 8)),
      ], limit: 2);

      expect(items, hasLength(2));
      expect(items.first.entryId, 'b');
      expect(items.last.entryId, 'c');
    });

    test('subtitle carries the real description and flow', () {
      final items = FinancialActivityBuilder.build([
        entry(
          id: 'e1',
          createdAt: DateTime(2026, 10, 2, 9),
          kind: FinancialFlowKind.income,
          description: 'Sinal do evento',
        ),
      ]);

      expect(items.single.subtitle, 'Sinal do evento · Receita');
    });
  });
}
