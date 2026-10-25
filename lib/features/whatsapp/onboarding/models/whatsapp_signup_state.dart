import 'dart:convert';

/// D1.2 — `state` do Embedded Signup, com a porta do loopback embutida.
///
/// Por que a porta vai no `state`: a página de retorno é **estática e
/// compartilhada**, servida por HTTPS e usada por qualquer instalação. Ela não
/// pode ter a porta gravada, e a porta do loopback só existe quando o servidor
/// local faz o `bind`. Embarcar a porta no `state` — que a Meta devolve
/// intacto — resolve a ordem de inicialização sem exigir configuração por
/// instalação.
///
/// **A porta não é segredo.** O que protege contra resposta forjada é o
/// `nonce`: imprevisível, 32 caracteres, uso único, comparado na volta.
///
/// Formato: `base64url(JSON {"n":"<nonce>","p":<porta>})`, sem padding.
class WhatsAppSignupState {
  const WhatsAppSignupState({required this.nonce, this.loopbackPort});

  /// 32 caracteres alfanuméricos (~190 bits de entropia).
  static const nonceLength = 32;

  /// Faixa de portas dinâmicas/efêmeras aceitas na decodificação.
  static const minPort = 1024;
  static const maxPort = 65535;

  /// Limite defensivo: um `state` maior que isso não é nosso.
  static const maxEncodedLength = 220;

  final String nonce;

  /// `null` quando o `state` é só o nonce (fluxo por redirect, sem loopback).
  final int? loopbackPort;

  String encode() {
    final payload = <String, Object>{'n': nonce, 'p': ?loopbackPort};
    return base64Url
        .encode(utf8.encode(jsonEncode(payload)))
        .replaceAll('=', '');
  }

  /// Decodifica de forma **fail-closed**.
  ///
  /// Qualquer desvio devolve `null`: tamanho excedido, base64 inválido, JSON
  /// não-objeto, nonce fora do formato ou porta fora da faixa. Nunca "tenta
  /// consertar" um `state` estranho.
  static WhatsAppSignupState? tryDecode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.length > maxEncodedLength) return null;

    final padding = trimmed.length % 4 == 0
        ? ''
        : '=' * (4 - trimmed.length % 4);
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(base64Url.decode('$trimmed$padding')));
    } on FormatException {
      return null;
    } catch (_) {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;

    final nonce = decoded['n'];
    if (nonce is! String || !_noncePattern.hasMatch(nonce)) return null;

    final rawPort = decoded['p'];
    if (rawPort == null) {
      return WhatsAppSignupState(nonce: nonce, loopbackPort: null);
    }
    final port = rawPort is int ? rawPort : int.tryParse('$rawPort');
    if (port == null || port < minPort || port > maxPort) return null;

    return WhatsAppSignupState(nonce: nonce, loopbackPort: port);
  }

  static final _noncePattern = RegExp('^[A-Za-z0-9]{$nonceLength}\$');

  /// Compara o `state` devolvido com o esperado.
  ///
  /// Ambos os campos precisam bater: um `state` com o nonce certo mas porta
  /// trocada é recusado (indica adulteração, já que o nonce é de uso único e
  /// nunca sai do par app↔Meta).
  bool matches(String returnedState) {
    final returned = WhatsAppSignupState.tryDecode(returnedState);
    if (returned == null) return false;
    if (returned.nonce != nonce) return false;
    if (returned.loopbackPort != loopbackPort) return false;
    return true;
  }
}
