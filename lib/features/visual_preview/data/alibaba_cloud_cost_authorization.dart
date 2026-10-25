/// Autorização explícita de custo para a geração de imagem paga.
///
/// A geração no Alibaba Cloud Model Studio é **cobrada por imagem**. Ter a
/// credencial configurada (`ALIBABA_CLOUD_API_KEY` + workspace) não é, por si
/// só, autorização de gasto: um build com a chave presente poderia disparar
/// cobrança por um toque acidental na interface.
///
/// Por isso o custo é autorizado por uma flag **separada e explícita**,
/// `ALIBABA_CLOUD_PAID_GENERATION`, que vive no mesmo arquivo local não
/// versionado (`env.alibaba.json`). Sem ela, o app usa o provedor conceitual
/// ([MockVisualRenderProvider]) e **nenhuma** requisição sai para o provedor
/// pago — mesmo com a chave real presente.
///
/// Regra de leitura: o padrão é `false`. Só o valor exato `true` (ignorando
/// caixa e espaços) autoriza. Qualquer outro texto — inclusive um sentinela de
/// preenchimento — mantém a autorização negada.
abstract interface class AlibabaCloudCostAuthorization {
  /// `true` somente com autorização explícita e inequívoca de custo.
  bool get isAuthorized;
}

/// Lê a autorização da variável de build `ALIBABA_CLOUD_PAID_GENERATION`.
class EnvAlibabaCloudCostAuthorization implements AlibabaCloudCostAuthorization {
  const EnvAlibabaCloudCostAuthorization();

  /// Nome do define lido em compile-time.
  static const String flagName = 'ALIBABA_CLOUD_PAID_GENERATION';

  @override
  bool get isAuthorized {
    const raw = String.fromEnvironment(flagName);
    return parse(raw);
  }

  /// Interpretação do valor da flag. Exposta para teste: a decisão é pura e
  /// não depende do ambiente de build.
  static bool parse(String? raw) => raw?.trim().toLowerCase() == 'true';
}

/// Autorização negada — usada quando nenhuma flag é fornecida.
class DeniedAlibabaCloudCostAuthorization
    implements AlibabaCloudCostAuthorization {
  const DeniedAlibabaCloudCostAuthorization();

  @override
  bool get isAuthorized => false;
}
