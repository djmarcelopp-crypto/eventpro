import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/models/quote_edit_mode.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';

void main() {
  group('QuoteEditModeResolver', () {
    test('rascunho edita tudo', () {
      final mode = QuoteEditModeResolver.resolve(QuoteStatus.draft);
      expect(mode, QuoteEditMode.draftEdit);
      expect(mode.isEditable, isTrue);
      expect(mode.isRevision, isFalse);
      expect(mode.isCreation, isFalse);
    });

    test('aprovado entra em modo revisão', () {
      final mode = QuoteEditModeResolver.resolve(QuoteStatus.approved);
      expect(mode, QuoteEditMode.eventRevision);
      expect(mode.isEditable, isTrue);
      expect(mode.isRevision, isTrue);
      expect(mode.isCreation, isFalse);
    });

    test('enviado, recusado e cancelado ficam bloqueados', () {
      for (final status in [
        QuoteStatus.sent,
        QuoteStatus.rejected,
        QuoteStatus.cancelled,
      ]) {
        final mode = QuoteEditModeResolver.resolve(status);
        expect(mode, QuoteEditMode.locked, reason: 'status $status');
        expect(mode.isEditable, isFalse);
        expect(mode.isRevision, isFalse);
      }
    });

    test('criação não é revisão nem edição de existente', () {
      const mode = QuoteEditMode.creation;
      expect(mode.isCreation, isTrue);
      expect(mode.isRevision, isFalse);
      expect(mode.isEditable, isTrue);
    });

    test('somente o status aprovado produz modo revisão', () {
      final revisionModes = QuoteStatus.values
          .where((status) => QuoteEditModeResolver.resolve(status).isRevision)
          .toList();
      expect(revisionModes, [QuoteStatus.approved]);
    });
  });
}
