/// D1 — resumo do resultado de uma sincronização do inbox WhatsApp.
class WhatsAppSyncResult {
  const WhatsAppSyncResult({
    required this.fetched,
    required this.processed,
    required this.replied,
    required this.failed,
    required this.skippedDuplicates,
  });

  final int fetched;
  final int processed;
  final int replied;
  final int failed;
  final int skippedDuplicates;

  bool get succeeded => fetched > 0 && failed == 0;
}
