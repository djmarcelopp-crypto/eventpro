import 'dart:convert';

/// D1.2 — `sessionInfo` devolvido pelo Embedded Signup v4.
///
/// A Meta entrega esse objeto por `postMessage` (`sessionInfoVersion: "3"`) com
/// os ativos escolhidos no diálogo. A partir dele sabemos **qual** número e
/// **qual** WABA foram autorizados — sem isso, o `code` sozinho não diz nada.
///
/// O parser aceita snake_case (payload real da Meta) e camelCase (payload
/// normalizado por algumas versões do JS SDK), e nunca lança: devolve `null`
/// quando faltam identificadores essenciais.
class WhatsAppSignupSessionInfo {
  const WhatsAppSignupSessionInfo({
    required this.wabaId,
    required this.phoneNumberId,
    this.businessId,
    this.isOnBizApp,
    this.isEmbeddedSignup,
    this.isCoexistence,
    this.configId,
    this.hasWhatsappBusinessApp,
  });

  final String wabaId;
  final String phoneNumberId;
  final String? businessId;

  /// O número já está em uso no WhatsApp Business App do celular.
  ///
  /// É o pré-requisito da Coexistence — e a razão pela qual o `/register`
  /// tradicional falha com `is_on_biz_app: true`.
  final bool? isOnBizApp;

  final bool? isEmbeddedSignup;
  final bool? isCoexistence;
  final String? configId;

  /// v3: `true` quando a Meta detectou o app instalado no número.
  final bool? hasWhatsappBusinessApp;

  /// `true` quando o payload basta para dar sequência ao onboarding.
  bool get isComplete => wabaId.isNotEmpty && phoneNumberId.isNotEmpty;

  static final _idPattern = RegExp(r'^\d{5,32}$');

  bool get hasValidIds =>
      _idPattern.hasMatch(wabaId) && _idPattern.hasMatch(phoneNumberId);

  /// Interpreta o JSON cru do `postMessage`. Retorna `null` se não for um
  /// objeto com os dois ids válidos — payload truncado não deve virar request.
  static WhatsAppSignupSessionInfo? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('{')) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;
    return fromMap(decoded);
  }

  static WhatsAppSignupSessionInfo? fromMap(Map<String, dynamic> map) {
    // Alguns payloads aninham o objeto em `data`.
    final source = map['data'] is Map<String, dynamic>
        ? map['data'] as Map<String, dynamic>
        : map;

    final wabaId = _string(source, const ['waba_id', 'wabaId']);
    final phoneNumberId = _string(source, const [
      'phone_number_id',
      'phoneNumberId',
    ]);
    if (wabaId == null || phoneNumberId == null) return null;

    final info = WhatsAppSignupSessionInfo(
      wabaId: wabaId,
      phoneNumberId: phoneNumberId,
      businessId: _string(source, const ['business_id', 'businessId']),
      isOnBizApp: _bool(source, const ['is_on_biz_app', 'isOnBizApp']),
      isEmbeddedSignup: _bool(source, const [
        'is_embedded_signup',
        'isEmbeddedSignup',
      ]),
      isCoexistence: _bool(source, const ['is_coexistence', 'isCoexistence']),
      configId: _string(source, const ['config_id', 'configId']),
      hasWhatsappBusinessApp: _bool(source, const [
        'has_whatsapp_business_app',
        'hasWhatsappBusinessApp',
      ]),
    );
    return info.isComplete && info.hasValidIds ? info : null;
  }

  static String? _string(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is int) return '$value';
    }
    return null;
  }

  static bool? _bool(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is bool) return value;
      if (value == 'true') return true;
      if (value == 'false') return false;
    }
    return null;
  }
}
