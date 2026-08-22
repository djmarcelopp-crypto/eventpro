import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/models/operational_lot_summary.dart';
import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('OperationalLotSummary', () {
    test('empty summary has zero total', () {
      const summary = OperationalLotSummary();
      expect(summary.total, 0);
    });

    test('fromLots counts every status', () {
      final lots = [
        buildOperationalLot(),
        buildOperationalLot(
          id: 'lot-2',
          status: OperationalLotStatus.inOperation,
        ),
        buildOperationalLot(
          id: 'lot-3',
          status: OperationalLotStatus.finalized,
        ),
        buildOperationalLot(
          id: 'lot-4',
          status: OperationalLotStatus.finalized,
        ),
        buildOperationalLot(
          id: 'lot-5',
          status: OperationalLotStatus.cancelled,
        ),
      ];

      final summary = OperationalLotSummary.fromLots(lots);

      expect(summary.planned, 1);
      expect(summary.inOperation, 1);
      expect(summary.finalized, 2);
      expect(summary.cancelled, 1);
      expect(summary.total, 5);
    });

    test('countFor maps a status to its count', () {
      final lots = [
        buildOperationalLot(status: OperationalLotStatus.preparing),
        buildOperationalLot(
          id: 'lot-2',
          status: OperationalLotStatus.preparing,
        ),
      ];

      final summary = OperationalLotSummary.fromLots(lots);

      expect(summary.countFor(OperationalLotStatus.preparing), 2);
      expect(summary.countFor(OperationalLotStatus.ready), 0);
    });
  });
}
