import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('OperationalLot', () {
    test('snapshots header fields at creation', () {
      final lot = buildOperationalLot();

      expect(lot.id, 'lot-1');
      expect(lot.quoteId, 'quote-1');
      expect(lot.number, 'LOT-2026-0001');
      expect(lot.status, OperationalLotStatus.planned);
      expect(lot.eventName, 'Casamento Ana & João');
      expect(lot.clientName, 'Ana Silva');
      expect(lot.eventDate, DateTime.utc(2026, 3, 14));
      expect(lot.venueName, 'Espaço Villa');
      expect(lot.responsibleTeamMemberId, 'tm-1');
    });

    test('isOperable and isLocked reflect terminal statuses', () {
      final planned = buildOperationalLot();
      expect(planned.isOperable, isTrue);
      expect(planned.isLocked, isFalse);

      final finalized = buildOperationalLot(
        status: OperationalLotStatus.finalized,
        finalizedAt: DateTime.utc(2026, 3, 16, 9, 0),
      );
      expect(finalized.isFinalized, isTrue);
      expect(finalized.isOperable, isFalse);
      expect(finalized.isLocked, isTrue);

      final cancelled = buildOperationalLot(
        status: OperationalLotStatus.cancelled,
        cancelledAt: DateTime.utc(2026, 3, 15, 9, 0),
      );
      expect(cancelled.isCancelled, isTrue);
      expect(cancelled.isOperable, isFalse);
      expect(cancelled.isLocked, isTrue);
    });

    test('copyWith updates fields and preserves the rest', () {
      final lot = buildOperationalLot();
      final updated = lot.copyWith(
        status: OperationalLotStatus.preparing,
        notes: 'Prioridade para o cliente',
      );

      expect(updated.id, lot.id);
      expect(updated.status, OperationalLotStatus.preparing);
      expect(updated.notes, 'Prioridade para o cliente');
      expect(updated.eventName, lot.eventName);
      expect(updated.createdAt, lot.createdAt);
    });

    test('copyWith clears optional fields when requested', () {
      final lot = buildOperationalLot(notes: 'nota');

      final cleared = lot.copyWith(clearNotes: true, clearEventDate: true);

      expect(cleared.notes, isNull);
      expect(cleared.eventDate, isNull);
      expect(cleared.eventName, lot.eventName);
    });

    test('equality and hashCode follow the fields', () {
      final a = buildOperationalLot();
      final b = buildOperationalLot();
      expect(a, b);
      expect(a.hashCode, b.hashCode);

      expect(a.copyWith(number: 'LOT-2026-0002'), isNot(a));
    });
  });
}
