/// D1.2 — trava de registro real do número.
///
/// O `register` é a única ação do fluxo que muda o estado do número na Meta e,
/// por isso, exige **três** condições independentes. Falhar qualquer uma
/// mantém o número exatamente como está hoje (`is_on_biz_app: true`,
/// `ON_PREMISE`), sem risco de migração destrutiva.
///
/// 1. Build compilado com `--dart-define=WHATSAPP_ALLOW_REGISTER=true`;
/// 2. Confirmação digitada, idêntica a [requiredConfirmation];
/// 3. Número alvo igual ao esperado (evita registrar por engano outro ativo).
///
/// O padrão de fábrica — sem `dart-define` — é **bloqueado**.
class WhatsAppRegistrationGuard {
  const WhatsAppRegistrationGuard({
    required this.buildAllowsRegistration,
    this.expectedPhoneNumberId,
  });

  /// Lido em tempo de compilação. Ausente = `false` = registro bloqueado.
  static const buildFlag = bool.fromEnvironment('WHATSAPP_ALLOW_REGISTER');

  /// Texto que o operador precisa digitar. Literal de propósito: obriga uma
  /// ação deliberada, não um clique reflexo.
  static const requiredConfirmation = 'REGISTRAR';

  /// Instância padrão do app: respeita o build flag.
  factory WhatsAppRegistrationGuard.fromBuild({
    String? expectedPhoneNumberId,
  }) {
    return WhatsAppRegistrationGuard(
      buildAllowsRegistration: buildFlag,
      expectedPhoneNumberId: expectedPhoneNumberId,
    );
  }

  final bool buildAllowsRegistration;
  final String? expectedPhoneNumberId;

  /// `true` quando o build permite a ação, independente da confirmação.
  bool get isBuildArmed => buildAllowsRegistration;

  /// Decide se o registro pode ser executado agora.
  ///
  /// [typedConfirmation] é comparado sem tolerância a caixa/espaço: um typo
  /// deve bloquear, não "quase" autorizar.
  bool canRegister({
    required String typedConfirmation,
    String? phoneNumberId,
  }) {
    if (!buildAllowsRegistration) return false;
    if (typedConfirmation != requiredConfirmation) return false;
    final expected = expectedPhoneNumberId?.trim();
    if (expected != null && expected.isNotEmpty) {
      if ((phoneNumberId ?? '').trim() != expected) return false;
    }
    return true;
  }

  /// Motivo da recusa, para a UI explicar em vez de só desabilitar o botão.
  String? rejectionReason({
    required String typedConfirmation,
    String? phoneNumberId,
  }) {
    if (!buildAllowsRegistration) return 'build_flag_off';
    if (typedConfirmation != requiredConfirmation) {
      return 'confirmation_mismatch';
    }
    final expected = expectedPhoneNumberId?.trim();
    if (expected != null &&
        expected.isNotEmpty &&
        (phoneNumberId ?? '').trim() != expected) {
      return 'phone_number_mismatch';
    }
    return null;
  }
}
