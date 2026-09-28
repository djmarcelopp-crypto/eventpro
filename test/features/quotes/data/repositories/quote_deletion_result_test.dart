import 'package:eventpro/features/quotes/data/repositories/quote_deletion_result.dart';
import 'package:eventpro/features/quotes/quote_list_feedback.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuoteDeletionResult (D0)', () {
    test('allowed reflete isDeleted', () {
      const result = QuoteDeletionResult(status: QuoteDeletionStatus.deleted);

      expect(result.isDeleted, isTrue);
      expect(result.blockReasons, isEmpty);
    });

    test('blocked com motivos não é deletado', () {
      const result = QuoteDeletionResult(
        status: QuoteDeletionStatus.blocked,
        blockReasons: [QuoteDeletionBlockReason.contracts],
      );

      expect(result.isDeleted, isFalse);
      expect(result.blockReasons, [QuoteDeletionBlockReason.contracts]);
    });

    test('blockingDeletionMessage descreve cada vínculo', () {
      expect(
        QuoteListFeedbackPresenter.blockingDeletionMessage([
          QuoteDeletionBlockReason.contracts,
          QuoteDeletionBlockReason.invoices,
          QuoteDeletionBlockReason.operationalLots,
          QuoteDeletionBlockReason.financialEntries,
        ]),
        contains('contrato'),
      );
      expect(
        QuoteListFeedbackPresenter.blockingDeletionMessage([
          QuoteDeletionBlockReason.contracts,
        ]),
        contains('contrato(s)'),
      );
      expect(
        QuoteListFeedbackPresenter.blockingDeletionMessage([
          QuoteDeletionBlockReason.operationalLots,
        ]),
        contains('lote(s) operacional(is)'),
      );
      expect(
        QuoteListFeedbackPresenter.blockingDeletionMessage(const []),
        'Não é possível excluir este orçamento.',
      );
    });
  });
}
