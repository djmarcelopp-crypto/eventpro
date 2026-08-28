import '../../models/quote_status.dart';
import '../models/quote_pdf_status_overlay.dart';

/// Política de apresentação do status no PDF de orçamento.
///
/// Documentos comerciais de produção nunca carregam marca de
/// desenvolvimento. Um orçamento em rascunho (draft) gera um documento FINAL
/// e limpo, pronto para envio ao cliente: sem marca d'água, sem badge e sem a
/// coluna de status no cabeçalho.
///
/// Os estados comerciais (ENVIADO/APROVADO/RECUSADO/CANCELADO) continuam
/// sinalizados no documento — são informações do ciclo de vida, não marcas de
/// desenvolvimento.
abstract class QuotePdfStatusPolicy {
  static const rejectedWatermark = 'RECUSADO';
  static const cancelledWatermark = 'CANCELADO';

  static const sentBadge = 'ENVIADO';
  static const approvedBadge = 'APROVADO';
  static const rejectedBadge = 'RECUSADO';
  static const cancelledBadge = 'CANCELADO';

  static QuotePdfStatusOverlay overlayFor(QuoteStatus status) {
    return switch (status) {
      QuoteStatus.draft => const QuotePdfStatusOverlay(),
      QuoteStatus.sent => const QuotePdfStatusOverlay(badgeText: sentBadge),
      QuoteStatus.approved => const QuotePdfStatusOverlay(
        badgeText: approvedBadge,
      ),
      QuoteStatus.rejected => const QuotePdfStatusOverlay(
        watermarkText: rejectedWatermark,
        badgeText: rejectedBadge,
      ),
      QuoteStatus.cancelled => const QuotePdfStatusOverlay(
        watermarkText: cancelledWatermark,
        badgeText: cancelledBadge,
      ),
    };
  }

  /// Rótulo de status exibível no documento. O rascunho não expõe nenhum
  /// rótulo: o PDF deve parecer um documento final, sem indicação de
  /// desenvolvimento.
  static String documentStatusLabel(QuoteStatus status) {
    return status == QuoteStatus.draft ? '' : status.label;
  }

  /// A coluna de status do cabeçalho só existe quando há estado comercial a
  /// comunicar (badge) ou um rótulo exibível. Um orçamento em rascunho não
  /// possui nenhum dos dois e, portanto, a coluna é omitida.
  static bool shouldShowStatusColumn(
    QuotePdfStatusOverlay overlay,
    String statusLabel,
  ) {
    return overlay.hasBadge || statusLabel.isNotEmpty;
  }

  static bool canPreview(QuoteStatus status) => true;

  static bool canExport(QuoteStatus status) => true;
}
