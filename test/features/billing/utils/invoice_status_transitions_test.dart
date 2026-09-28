import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/billing/utils/invoice_status_transitions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InvoiceStatusTransitions', () {
    test('allows draft→issued→paid→reversed and cancel from draft/issued', () {
      expect(
        InvoiceStatusTransitions.canTransition(
          InvoiceStatus.draft,
          InvoiceStatus.issued,
        ),
        isTrue,
      );
      expect(
        InvoiceStatusTransitions.canTransition(
          InvoiceStatus.issued,
          InvoiceStatus.paid,
        ),
        isTrue,
      );
      expect(
        InvoiceStatusTransitions.canTransition(
          InvoiceStatus.paid,
          InvoiceStatus.reversed,
        ),
        isTrue,
      );
      expect(
        InvoiceStatusTransitions.canTransition(
          InvoiceStatus.draft,
          InvoiceStatus.cancelled,
        ),
        isTrue,
      );
      expect(
        InvoiceStatusTransitions.canTransition(
          InvoiceStatus.issued,
          InvoiceStatus.cancelled,
        ),
        isTrue,
      );
    });

    test(
      'blocks pay draft, pay cancelled, cancel paid, regressions, repeats',
      () {
        expect(
          InvoiceStatusTransitions.canTransition(
            InvoiceStatus.draft,
            InvoiceStatus.paid,
          ),
          isFalse,
        );
        expect(
          InvoiceStatusTransitions.canTransition(
            InvoiceStatus.cancelled,
            InvoiceStatus.paid,
          ),
          isFalse,
        );
        expect(
          InvoiceStatusTransitions.canTransition(
            InvoiceStatus.paid,
            InvoiceStatus.cancelled,
          ),
          isFalse,
        );
        expect(
          InvoiceStatusTransitions.wouldRegress(
            InvoiceStatus.paid,
            InvoiceStatus.issued,
          ),
          isTrue,
        );
        expect(
          InvoiceStatusTransitions.canTransition(
            InvoiceStatus.issued,
            InvoiceStatus.issued,
          ),
          isFalse,
        );
        expect(
          InvoiceStatusTransitions.canTransition(
            InvoiceStatus.paid,
            InvoiceStatus.issued,
          ),
          isFalse,
        );
        expect(
          InvoiceStatusTransitions.canTransition(
            InvoiceStatus.cancelled,
            InvoiceStatus.issued,
          ),
          isFalse,
        );
      },
    );

    test('reversed is terminal — nothing exits it and only paid enters it', () {
      for (final target in InvoiceStatus.values) {
        expect(
          InvoiceStatusTransitions.canTransition(
            InvoiceStatus.reversed,
            target,
          ),
          isFalse,
          reason: 'reversed → $target deve ser bloqueado',
        );
      }
      // Só `paid` entra em `reversed`.
      for (final source in InvoiceStatus.values) {
        if (source == InvoiceStatus.paid) {
          continue;
        }
        expect(
          InvoiceStatusTransitions.canTransition(
            source,
            InvoiceStatus.reversed,
          ),
          isFalse,
          reason: '$source → reversed deve ser bloqueado',
        );
      }
      // Regressões a partir de reversed.
      expect(
        InvoiceStatusTransitions.wouldRegress(
          InvoiceStatus.reversed,
          InvoiceStatus.issued,
        ),
        isTrue,
      );
      expect(
        InvoiceStatusTransitions.wouldRegress(
          InvoiceStatus.reversed,
          InvoiceStatus.paid,
        ),
        isTrue,
      );
      expect(
        InvoiceStatusTransitions.wouldRegress(
          InvoiceStatus.cancelled,
          InvoiceStatus.reversed,
        ),
        isFalse,
      );
    });
  });
}
