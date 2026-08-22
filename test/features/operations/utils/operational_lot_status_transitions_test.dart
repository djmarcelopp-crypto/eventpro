import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/operational_lot_status_transitions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OperationalLotStatusTransitions.canTransition', () {
    test('happy path is forward-only', () {
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.planned,
          OperationalLotStatus.preparing,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.preparing,
          OperationalLotStatus.ready,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.ready,
          OperationalLotStatus.inOperation,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.inOperation,
          OperationalLotStatus.returning,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.returning,
          OperationalLotStatus.review,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.review,
          OperationalLotStatus.finalized,
        ),
        isTrue,
      );
    });

    test('self transitions are rejected', () {
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.planned,
          OperationalLotStatus.planned,
        ),
        isFalse,
      );
    });

    test('skipping stages is rejected', () {
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.planned,
          OperationalLotStatus.ready,
        ),
        isFalse,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.inOperation,
          OperationalLotStatus.finalized,
        ),
        isFalse,
      );
    });

    test('regressions are rejected', () {
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.review,
          OperationalLotStatus.inOperation,
        ),
        isFalse,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.preparing,
          OperationalLotStatus.planned,
        ),
        isFalse,
      );
    });

    test('terminal statuses are frozen', () {
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.finalized,
          OperationalLotStatus.review,
        ),
        isFalse,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.cancelled,
          OperationalLotStatus.planned,
        ),
        isFalse,
      );
    });

    test('cancel is only allowed from planned/preparing', () {
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.planned,
          OperationalLotStatus.cancelled,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.preparing,
          OperationalLotStatus.cancelled,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.ready,
          OperationalLotStatus.cancelled,
        ),
        isFalse,
      );
      expect(
        OperationalLotStatusTransitions.canTransition(
          OperationalLotStatus.inOperation,
          OperationalLotStatus.cancelled,
        ),
        isFalse,
      );
    });
  });

  group('OperationalLotStatusTransitions.wouldRegress', () {
    test('detects backward moves', () {
      expect(
        OperationalLotStatusTransitions.wouldRegress(
          OperationalLotStatus.inOperation,
          OperationalLotStatus.ready,
        ),
        isTrue,
      );
      expect(
        OperationalLotStatusTransitions.wouldRegress(
          OperationalLotStatus.planned,
          OperationalLotStatus.preparing,
        ),
        isFalse,
      );
    });
  });
}
