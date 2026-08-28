import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_status_overlay.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_status_policy.dart';

void main() {
  group('QuotePdfStatusPolicy', () {
    test(
      'rascunho não exibe marca d\'água nem badge (documento final limpo)',
      () {
        final overlay = QuotePdfStatusPolicy.overlayFor(QuoteStatus.draft);

        expect(overlay.watermarkText, isNull);
        expect(overlay.badgeText, isNull);
        expect(overlay.hasWatermark, isFalse);
        expect(QuotePdfStatusPolicy.canPreview(QuoteStatus.draft), isTrue);
        expect(QuotePdfStatusPolicy.canExport(QuoteStatus.draft), isTrue);
      },
    );

    test('rascunho não expõe rótulo de status no documento', () {
      expect(
        QuotePdfStatusPolicy.documentStatusLabel(QuoteStatus.draft),
        isEmpty,
      );
    });

    test('rascunho omite a coluna de status do cabeçalho', () {
      final overlay = QuotePdfStatusPolicy.overlayFor(QuoteStatus.draft);
      final label = QuotePdfStatusPolicy.documentStatusLabel(QuoteStatus.draft);

      expect(
        QuotePdfStatusPolicy.shouldShowStatusColumn(overlay, label),
        isFalse,
      );
    });

    test('enviado usa badge ENVIADO sem marca d\'água', () {
      final overlay = QuotePdfStatusPolicy.overlayFor(QuoteStatus.sent);

      expect(overlay.watermarkText, isNull);
      expect(overlay.badgeText, 'ENVIADO');
      expect(
        QuotePdfStatusPolicy.documentStatusLabel(QuoteStatus.sent),
        'Enviado',
      );
    });

    test('aprovado usa badge APROVADO', () {
      final overlay = QuotePdfStatusPolicy.overlayFor(QuoteStatus.approved);

      expect(overlay.badgeText, 'APROVADO');
      expect(overlay.watermarkText, isNull);
      expect(
        QuotePdfStatusPolicy.documentStatusLabel(QuoteStatus.approved),
        'Aprovado',
      );
    });

    test('recusado usa marca d\'água e badge RECUSADO', () {
      final overlay = QuotePdfStatusPolicy.overlayFor(QuoteStatus.rejected);

      expect(overlay.watermarkText, 'RECUSADO');
      expect(overlay.badgeText, 'RECUSADO');
      expect(
        QuotePdfStatusPolicy.documentStatusLabel(QuoteStatus.rejected),
        'Recusado',
      );
    });

    test('cancelado usa marca d\'água e badge CANCELADO', () {
      final overlay = QuotePdfStatusPolicy.overlayFor(QuoteStatus.cancelled);

      expect(overlay.watermarkText, 'CANCELADO');
      expect(overlay.badgeText, 'CANCELADO');
      expect(
        QuotePdfStatusPolicy.documentStatusLabel(QuoteStatus.cancelled),
        'Cancelado',
      );
    });

    test('estados comerciais mantêm a coluna de status no documento', () {
      for (final status in [
        QuoteStatus.sent,
        QuoteStatus.approved,
        QuoteStatus.rejected,
        QuoteStatus.cancelled,
      ]) {
        final overlay = QuotePdfStatusPolicy.overlayFor(status);
        final label = QuotePdfStatusPolicy.documentStatusLabel(status);

        expect(
          QuotePdfStatusPolicy.shouldShowStatusColumn(overlay, label),
          isTrue,
          reason: status.name,
        );
      }
    });

    test('overlay vazio nunca é considerado watermark', () {
      const overlay = QuotePdfStatusOverlay();

      expect(overlay.hasWatermark, isFalse);
      expect(overlay.hasBadge, isFalse);
    });
  });
}
