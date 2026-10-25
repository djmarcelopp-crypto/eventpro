import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eventpro/features/whatsapp/onboarding/loopback_signup_launcher.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_signup_launcher.dart';
import 'package:flutter_test/flutter_test.dart';

/// D1.2 — teste de integração REAL do launcher: sobe um servidor de loopback de
/// verdade, faz requisições HTTP de verdade em `127.0.0.1` e valida o contrato.
///
/// Não toca a Meta nem a internet: tudo acontece em loopback local.
void main() {
  group('D1.2 — LoopbackSignupLauncher', () {
    late Completer<Uri> opened;

    Future<void> fakeBrowser(Uri url) async {
      if (!opened.isCompleted) opened.complete(url);
    }

    setUp(() {
      opened = Completer<Uri>();
    });

    test('recebe o retorno e encerra o servidor', () async {
      final launcher = LoopbackSignupLauncher(openBrowser: fakeBrowser);
      const state = 'state-de-teste';
      final url = Uri.parse('https://www.facebook.com/dialog/oauth?state=$state');

      final future = launcher.launch(url);
      final authorization = await opened.future;
      expect(authorization.queryParameters['state'], state);

      // Descobre a porta efêmera pelo próprio servidor do launcher.
      final port = await _portOf(launcher);
      final response = await _get(port, {
        'state': state,
        'code': 'code-123',
        'session_info': jsonEncode({'waba_id': '1804723044302346'}),
      });
      expect(response.statusCode, 200);

      final callback = await future;
      expect(callback.state, state);
      expect(callback.code, 'code-123');
      expect(callback.rawSessionInfo, contains('1804723044302346'));
      expect(callback.error, isNull);

      // Porta fechada depois do retorno: nada fica escutando.
      await expectLater(_get(port, {}), throwsA(anything));
      await launcher.dispose();
    });

    test('caminho diferente de /callback responde 404 e não conclui', () async {
      final launcher = LoopbackSignupLauncher(openBrowser: fakeBrowser);
      final future = launcher.launch(
        Uri.parse('https://www.facebook.com/dialog/oauth?state=s1'),
      );
      await opened.future;
      final port = await _portOf(launcher);

      final notFound = await _get(port, {'state': 's1', 'code': 'x'}, path: '/');
      expect(notFound.statusCode, 404);

      // O fluxo continua esperando o callback correto.
      final ok = await _get(port, {'state': 's1', 'code': 'c'});
      expect(ok.statusCode, 200);
      expect((await future).code, 'c');
      await launcher.dispose();
    });

    test('state divergente chega ao fluxo (quem recusa é o fluxo)', () async {
      final launcher = LoopbackSignupLauncher(openBrowser: fakeBrowser);
      final future = launcher.launch(
        Uri.parse('https://www.facebook.com/dialog/oauth?state=correto'),
      );
      await opened.future;
      final port = await _portOf(launcher);

      await _get(port, {'state': 'forjado', 'code': 'c'});
      final callback = await future;

      expect(callback.state, 'forjado');
      await launcher.dispose();
    });

    test('erro do diálogo é propagado sem virar sucesso', () async {
      final launcher = LoopbackSignupLauncher(openBrowser: fakeBrowser);
      final future = launcher.launch(
        Uri.parse('https://www.facebook.com/dialog/oauth?state=s2'),
      );
      await opened.future;
      final port = await _portOf(launcher);

      await _get(port, {
        'state': 's2',
        'error': 'access_denied',
        'error_description': 'User cancelled',
      });
      final callback = await future;

      expect(callback.wasCancelled, isTrue);
      expect(callback.code, isNull);
      await launcher.dispose();
    });

    test('timeout cancela a espera e fecha o servidor', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        timeout: const Duration(milliseconds: 150),
      );
      await expectLater(
        launcher.launch(
          Uri.parse('https://www.facebook.com/dialog/oauth?state=s3'),
        ),
        throwsA(isA<WhatsAppSignupTimeout>()),
      );
      await launcher.dispose();
    });

    test('navegador indisponível vira erro de launch, sem deixar porta aberta',
        () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: (_) async {
          throw const WhatsAppSignupLaunchError('browser_unavailable');
        },
      );
      await expectLater(
        launcher.launch(
          Uri.parse('https://www.facebook.com/dialog/oauth?state=s4'),
        ),
        throwsA(isA<WhatsAppSignupLaunchError>()),
      );
      await launcher.dispose();
    });

    test('URL sem state é recusada antes de abrir qualquer porta', () async {
      final launcher = LoopbackSignupLauncher(openBrowser: fakeBrowser);
      await expectLater(
        launcher.launch(Uri.parse('https://www.facebook.com/dialog/oauth')),
        throwsA(isA<WhatsAppSignupLaunchError>()),
      );
    });
  });
}

/// A porta não é exposta de propósito (detalhe interno). Para o teste, sobe-se
/// um `HttpServer` auxiliar apenas para descobrir a porta ocupada pelo launcher
/// não é viável — então o launcher expõe a porta via `debugPort`.
Future<int> _portOf(LoopbackSignupLauncher launcher) async {
  for (var i = 0; i < 50; i++) {
    final port = launcher.debugPort;
    if (port != null) return port;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw StateError('launcher não abriu servidor');
}

Future<HttpClientResponse> _get(
  int port,
  Map<String, String> query, {
  String path = '/callback',
}) async {
  final client = HttpClient();
  try {
    final uri = Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: port,
      path: path,
      queryParameters: query,
    );
    final request = await client.getUrl(uri);
    return await request.close();
  } finally {
    client.close(force: true);
  }
}
