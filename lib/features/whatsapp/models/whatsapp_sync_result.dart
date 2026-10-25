/// D1 — resumo do resultado de uma sincronização do inbox WhatsApp.
class WhatsAppSyncResult {
  const WhatsAppSyncResult({
    required this.fetched,
    required this.processed,
    required this.replied,
    required this.failed,
    required this.skippedDuplicates,
    this.drafted = 0,
  });

  final int fetched;
  final int processed;
  final int replied;
  final int failed;
  final int skippedDuplicates;

  /// D1.1 — respostas preparadas que ficaram aguardando aprovação humana.
  ///
  /// Sempre `0` no modo automático. Somado a [replied] e [failed] explica
  /// todas as mensagens processadas que tinham resposta proposta.
  final int drafted;

  /// `true` apenas quando houve mensagens e nenhuma falha — rascunhos
  /// aguardando aprovação **não** contam como falha (nada foi enviado).
  bool get succeeded => fetched > 0 && failed == 0;

  /// D1.1 — `true` quando a sincronização deixou respostas para revisão.
  bool get hasPendingApprovals => drafted > 0;
}
