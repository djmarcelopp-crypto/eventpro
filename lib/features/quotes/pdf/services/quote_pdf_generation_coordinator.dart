import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/quotes_provider.dart';
import '../models/quote_pdf_background_type.dart';
import '../models/quote_pdf_ready_data.dart';
import '../providers/quote_pdf_providers.dart';
import '../utils/quote_pdf_document_builder.dart';
import '../utils/quote_pdf_filename_builder.dart';

abstract class QuotePdfGenerationCoordinator {
  static Future<QuotePdfGenerationResult> generate({
    required Ref ref,
    required String quoteId,
    QuotePdfBackgroundType backgroundType = QuotePdfBackgroundType.white,
    Uint8List? paperBackgroundBytes,
  }) async {
    final quote = ref.read(quotesProvider.notifier).findById(quoteId);
    if (quote == null) {
      return const QuotePdfGenerationFailed();
    }

    final buildResult = QuotePdfDocumentBuilder.build(quote);
    if (buildResult is QuotePdfBuildBlocked) {
      return QuotePdfGenerationBlocked(buildResult.message);
    }

    final success = buildResult as QuotePdfBuildSuccess;

    try {
      // Issuer logo: strictly the company custom logo (secondary). The
      // OPPER PRO platform logo is still loaded and passed for API
      // compatibility, but it is no longer rendered on the document — the
      // issuing company is the protagonist.
      final logoBytes = await ref
          .read(quotePdfLogoLoaderProvider)
          .loadIssuerOnly(logoReference: success.data.company.logoReference);
      final eventProLogoBytes = await ref
          .read(quotePdfLogoLoaderProvider)
          .loadEventProOfficial();
      final fonts = await ref.read(quotePdfFontsProvider.future);
      final bytes = await ref
          .read(quotePdfGeneratorProvider)
          .generate(
            data: success.data,
            fonts: fonts,
            logoBytes: logoBytes,
            eventProLogoBytes: eventProLogoBytes,
            backgroundType: backgroundType,
            paperBackgroundBytes: paperBackgroundBytes,
          );

      return QuotePdfGenerationReady(
        QuotePdfReadyData(
          bytes: bytes,
          filename: QuotePdfFilenameBuilder.build(
            quote.number,
            quote.eventSnapshot.name,
          ),
          quoteNumber: quote.number,
        ),
      );
    } catch (_) {
      return const QuotePdfGenerationFailed();
    }
  }
}
