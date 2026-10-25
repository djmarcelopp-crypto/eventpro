import 'image_credential_guard.dart';

/// Guarda contra os sentinelas "preencha aqui" dos arquivos de build.
///
/// `env*.json` traz `ALIBABA_CLOUD_API_KEY: "COLE_SUA_CHAVE_AQUI"` e
/// `ALIBABA_CLOUD_WORKSPACE_ID: "COLE_SEU_WORKSPACE_ID_AQUI"` como espaço a
/// preencher. Como os dois campos vêm **não vazios**, a checagem de presença
/// sozinha (`isEmpty`) os aceitava como credencial real:
///
/// * a seleção de provider escolhia o adapter Alibaba Cloud (REAL);
/// * qualquer toque em "Gerar Imagem" tentava uma chamada de rede paga
///   para `COLE_SEU_WORKSPACE_ID_AQUI.ap-southeast-1.maas.aliyuncs.com`;
/// * o preview conceitual ([MockVisualRenderProvider]) — comportamento
///   documentado quando não há credencial de verdade — nunca acontecia, e o
///   usuário via "provedor indisponível" em vez de um preview.
///
/// A regra aqui é falhar **fechado**: texto de sentinela é ausência de
/// credencial, não credencial.
///
/// A lista de sentinelas passou a ser única e compartilhada em
/// [ImageCredentialGuard] quando um segundo provedor (OpenAI) entrou em cena —
/// a regra é sobre o formato do build, não sobre o fornecedor. Esta classe
/// permanece como a API pública do módulo Alibaba e delega, sem mudar
/// comportamento.
abstract final class AlibabaCloudPlaceholderGuard {
  /// Marcadores usados pelos arquivos de build e pelas instruções de setup.
  static const List<String> _sentinels = ImageCredentialGuard.sentinels;

  /// `true` quando o valor é ausente, vazio ou um sentinela de preenchimento.
  static bool isSentinel(String? value) => ImageCredentialGuard.isSentinel(value);

  /// `true` quando o valor pode ser usado como credencial/configuração real.
  static bool isReal(String? value) => ImageCredentialGuard.isReal(value);

  /// Lista efetivamente aplicada (exposta para auditoria/diagnóstico).
  static List<String> get appliedSentinels => _sentinels;
}
