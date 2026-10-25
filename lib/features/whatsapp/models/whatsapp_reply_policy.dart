/// D1.1 — como o OPPER PRO trata a resposta proposta para uma mensagem nova.
enum WhatsAppReplyPolicy {
  /// Envia a resposta imediatamente (comportamento original do D1).
  automatic,

  /// Grava a resposta como rascunho e espera aprovação humana explícita.
  ///
  /// É o padrão da interface: nenhuma mensagem sai para um cliente real sem
  /// alguém do escritório tocar em "Aprovar e enviar".
  manualApproval,
}
