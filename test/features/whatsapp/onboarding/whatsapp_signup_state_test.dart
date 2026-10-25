import 'dart:convert';

import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// D1.3 — o `state` é o elo entre a sessão local e o retorno da Meta.
///
/// Ele carrega o `nonce` (anti-CSRF) e a porta do loopback (B3). Um erro aqui
/// derruba a correlação ou abre espaço para resposta forjada — por isso a
/// decodificação é testada no caminho feliz **e** em cada adulteração.
const _nonce = 'abcdefghijklmnopqrstuvwxyz012345';

void main() {
  group('D1.3 — WhatsAppSignupState', () {
    test('ida e volta preserva nonce e porta', () {
      final state = WhatsAppSignupState(nonce: _nonce, loopbackPort: 51234);
      final decoded = WhatsAppSignupState.tryDecode(state.encode())!;

      expect(decoded.nonce, _nonce);
      expect(decoded.loopbackPort, 51234);
    });

    test('codificação é base64url sem padding e não expõe JSON cru', () {
      final encoded = WhatsAppSignupState(
        nonce: _nonce,
        loopbackPort: 51234,
      ).encode();

      expect(encoded, isNot(contains('=')));
      expect(encoded, isNot(contains('+')));
      expect(encoded, isNot(contains('/')));
      expect(encoded, isNot(contains('{')));
    });

    test('sem porta representa o fluxo por redirect', () {
      final decoded = WhatsAppSignupState.tryDecode(
        WhatsAppSignupState(nonce: _nonce, loopbackPort: null).encode(),
      )!;
      expect(decoded.loopbackPort, isNull);
    });

    test('recusa entradas malformadas', () {
      expect(WhatsAppSignupState.tryDecode(''), isNull);
      expect(WhatsAppSignupState.tryDecode('   '), isNull);
      expect(WhatsAppSignupState.tryDecode('não-é-base64'), isNull);
      expect(
        WhatsAppSignupState.tryDecode(base64Url.encode(utf8.encode('[]'))),
        isNull,
      );
      expect(
        WhatsAppSignupState.tryDecode(
          base64Url.encode(utf8.encode(jsonEncode({'n': 'curto'}))),
        ),
        isNull,
      );
      expect(
        WhatsAppSignupState.tryDecode(
          base64Url.encode(utf8.encode(jsonEncode({'n': 'a' * 40}))),
        ),
        isNull,
      );
      // nonce com caractere não alfanumérico
      expect(
        WhatsAppSignupState.tryDecode(
          base64Url.encode(
            utf8.encode(jsonEncode({'n': 'abc-def-ghi-jkl-mno-pqr-stu-vwx'})),
          ),
        ),
        isNull,
      );
    });

    test('recusa porta fora da faixa ou não numérica', () {
      for (final port in [0, 80, 1023, 70000, -1]) {
        final raw = base64Url.encode(
          utf8.encode(jsonEncode({'n': _nonce, 'p': port})),
        );
        expect(WhatsAppSignupState.tryDecode(raw), isNull, reason: '$port');
      }
      final notNumber = base64Url.encode(
        utf8.encode(jsonEncode({'n': _nonce, 'p': 'abc'})),
      );
      expect(WhatsAppSignupState.tryDecode(notNumber), isNull);
    });

    test('recusa state gigante antes de decodificar', () {
      final huge = 'a' * (WhatsAppSignupState.maxEncodedLength + 1);
      expect(WhatsAppSignupState.tryDecode(huge), isNull);
    });

    test('matches exige nonce E porta iguais', () {
      final state = WhatsAppSignupState(nonce: _nonce, loopbackPort: 51234);

      expect(state.matches(state.encode()), isTrue);
      // Nonce correto, porta trocada: adulteração, recusa.
      expect(
        state.matches(
          WhatsAppSignupState(nonce: _nonce, loopbackPort: 51235).encode(),
        ),
        isFalse,
      );
      // Porta correta, nonce trocado: CSRF, recusa.
      expect(
        state.matches(
          WhatsAppSignupState(
            nonce: 'zyxwvutsrqponmlkjihgfedcba987654',
            loopbackPort: 51234,
          ).encode(),
        ),
        isFalse,
      );
      // State de outro formato: recusa.
      expect(state.matches('state-simples'), isFalse);
      expect(state.matches(''), isFalse);
    });
  });
}
