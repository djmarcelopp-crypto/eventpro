import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eventpro/features/whatsapp/onboarding/loopback_signup_launcher.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_signup_launcher.dart';
import 'package:flutter_test/flutter_test.dart';

/// D1.3 — teste de integração REAL do launcher: sobe servidor de loopback de
/// verdade, faz HTTP de verdade em `127.0.0.1` e valida o contrato do relay.
///
/// Nada toca a Meta nem a internet: tudo acontece em loopback local.
const _returnOrigin = 'https://signup.exemplo.test';

void main() {
  group('D1.3 — LoopbackSignupLauncher', () {
    late Completer<Uri> opened;

    Future<void> fakeBrowser(Uri url) async {
      if (!opened.isCompleted) opened.complete(url);
    }

    setUp(() {
      opened = Completer<Uri>();
    });

    test('prepare devolve porta efêmera antes de qualquer URL', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      final port = await launcher.prepare();

      expect(port, isNotNull);
      expect(port, greaterThanOrEqualTo(1024));
      // Idempotente: a porta não muda entre prepare e launch.
      expect(await launcher.prepare(), port);
      await launcher.dispose();
    });

    test('recebe o relay POST e encerra o servidor', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      const state = 'estado-valido-123';

      final future = launcher.launch(
        Uri.parse('https://signup.exemplo.test/?state=$state'),
      );
      await opened.future;
      final port = launcher.debugPort!;

      final response = await _post(port, {
        'state': state,
        'code': 'code-123',
        'sessionInfo': jsonEncode({'waba_id': '1804723044302346'}),
      }, origin: _returnOrigin);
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

    test('Origin diferente da página de retorno é recusada', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      final future = launcher.launch(
        Uri.parse('https://signup.exemplo.test/?state=s-orig'),
      );
      await opened.future;
      final port = launcher.debugPort!;

      final forged = await _post(port, {
        'state': 's-orig',
        'code': 'code-atacante',
        'sessionInfo': '{}',
      }, origin: 'https://evil.test');
      expect(forged.statusCode, HttpStatus.forbidden);

      // A tentativa legítima continua valendo.
      final ok = await _post(port, {
        'state': 's-orig',
        'code': 'code-legitimo',
        'sessionInfo': '{"waba_id":"1804723044302346"}',
      }, origin: _returnOrigin);
      expect(ok.statusCode, 200);
      expect((await future).code, 'code-legitimo');
      await launcher.dispose();
    });

    test('preflight OPTIONS responde CORS e Private Network Access', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      final future = launcher.launch(
        Uri.parse('https://signup.exemplo.test/?state=s-pre'),
      );
      await opened.future;
      final port = launcher.debugPort!;

      final client = HttpClient();
      final request = await client.openUrl(
        'OPTIONS',
        Uri.parse('http://127.0.0.1:$port/callback'),
      );
      request.headers.set('origin', _returnOrigin);
      request.headers.set('access-control-request-method', 'POST');
      final response = await request.close();
      await response.drain<void>();
      client.close(force: true);

      expect(response.statusCode, HttpStatus.noContent);
      expect(
        response.headers.value('access-control-allow-origin'),
        _returnOrigin,
      );
      expect(
        response.headers.value('access-control-allow-private-network'),
        'true',
      );

      // Encerra a espera para não vazar timer.
      await _post(port, {
        'state': 's-pre',
        'code': 'c',
        'sessionInfo': '{}',
      }, origin: _returnOrigin);
      await future;
      await launcher.dispose();
    });

    test('state divergente é recusado sem concluir a espera', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      final future = launcher.launch(
        Uri.parse('https://signup.exemplo.test/?state=correto'),
      );
      await opened.future;
      final port = launcher.debugPort!;

      final forged = await _post(port, {
        'state': 'forjado',
        'code': 'code-atacante',
        'sessionInfo': '{"waba_id":"1804723044302346"}',
      }, origin: _returnOrigin);
      expect(forged.statusCode, HttpStatus.badRequest);

      final ok = await _post(port, {
        'state': 'correto',
        'code': 'code-real',
        'sessionInfo': '{"waba_id":"1804723044302346"}',
      }, origin: _returnOrigin);
      expect(ok.statusCode, 200);
      expect((await future).code, 'code-real');
      await launcher.dispose();
    });

    test('caminho diferente de /callback responde 404', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      final future = launcher.launch(
        Uri.parse('https://signup.exemplo.test/?state=s1'),
      );
      await opened.future;
      final port = launcher.debugPort!;

      final notFound = await _get(
        port,
        {'state': 's1'},
        path: '/',
        origin: _returnOrigin,
      );
      expect(notFound.statusCode, HttpStatus.notFound);

      final ok = await _get(port, {
        'state': 's1',
        'code': 'c',
      }, origin: _returnOrigin);
      expect(ok.statusCode, 200);
      expect((await future).code, 'c');
      await launcher.dispose();
    });

    test('erro do diálogo é propagado sem virar sucesso', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      final future = launcher.launch(
        Uri.parse('https://signup.exemplo.test/?state=s2'),
      );
      await opened.future;
      final port = launcher.debugPort!;

      await _post(port, {
        'state': 's2',
        'error': 'access_denied',
        'errorDescription': 'User cancelled',
      }, origin: _returnOrigin);
      final callback = await future;

      expect(callback.wasCancelled, isTrue);
      expect(callback.code, isNull);
      await launcher.dispose();
    });

    test('corpo grande é recusado sem travar o servidor', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      final future = launcher.launch(
        Uri.parse('https://signup.exemplo.test/?state=s-big'),
      );
      await opened.future;
      final port = launcher.debugPort!;

      final client = HttpClient();
      final request = await client.postUrl(
        Uri.parse('http://127.0.0.1:$port/callback'),
      );
      request.headers.set('origin', _returnOrigin);
      request.headers.contentType = ContentType.json;
      request.write('{"state":"s-big","pad":"${'x' * 17000}"}');
      final response = await request.close();
      await response.drain<void>();
      client.close(force: true);
      expect(response.statusCode, HttpStatus.badRequest);

      final ok = await _post(port, {
        'state': 's-big',
        'code': 'c',
        'sessionInfo': '{}',
      }, origin: _returnOrigin);
      expect(ok.statusCode, 200);
      await future;
      await launcher.dispose();
    });

    test('timeout cancela a espera e fecha o servidor', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        timeout: const Duration(milliseconds: 150),
        allowedRelayOrigin: _returnOrigin,
      );
      final port = await launcher.prepare();
      await expectLater(
        launcher.launch(Uri.parse('https://signup.exemplo.test/?state=s3')),
        throwsA(isA<WhatsAppSignupTimeout>()),
      );
      await expectLater(_get(port!, {}), throwsA(anything));
      await launcher.dispose();
    });

    test('navegador indisponível vira erro e fecha a porta', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: (_) async {
          throw const WhatsAppSignupLaunchError('browser_unavailable');
        },
        allowedRelayOrigin: _returnOrigin,
      );
      await launcher.prepare();
      await expectLater(
        launcher.launch(Uri.parse('https://signup.exemplo.test/?state=s4')),
        throwsA(isA<WhatsAppSignupLaunchError>()),
      );
      expect(launcher.debugPort, isNull);
      await launcher.dispose();
    });

    test('URL sem state é recusada antes de abrir qualquer porta', () async {
      final launcher = LoopbackSignupLauncher(
        openBrowser: fakeBrowser,
        allowedRelayOrigin: _returnOrigin,
      );
      await expectLater(
        launcher.launch(Uri.parse('https://signup.exemplo.test/')),
        throwsA(isA<WhatsAppSignupLaunchError>()),
      );
      expect(launcher.debugPort, isNull);
    });
  });
}

Future<HttpClientResponse> _post(
  int port,
  Map<String, String> body, {
  required String origin,
}) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('http://127.0.0.1:$port/callback'),
    );
    request.headers.set('origin', origin);
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(body));
    return await request.close();
  } finally {
    client.close(force: true);
  }
}

Future<HttpClientResponse> _get(
  int port,
  Map<String, String> query, {
  String path = '/callback',
  String? origin,
}) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri(
        scheme: 'http',
        host: '127.0.0.1',
        port: port,
        path: path,
        queryParameters: query,
      ),
    );
    if (origin != null) request.headers.set('origin', origin);
    return await request.close();
  } finally {
    client.close(force: true);
  }
}
