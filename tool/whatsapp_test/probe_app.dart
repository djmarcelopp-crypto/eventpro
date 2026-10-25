// D1.4 — sonda do APP contra o bridge REAL.
//
// Usa exatamente o mesmo `WhatsAppBridgeClient` que a tela WhatsApp usa
// (mesmo parser, mesmas exceções, mesmo bearer). Não é mock: se o bridge
// devolver algo que o app não entende, isto quebra.
//
//   dart run tool/whatsapp_test/probe_app.dart
//   dart run tool/whatsapp_test/probe_app.dart --endpoint http://127.0.0.1:8899 --key <chave>
//
// Sem `--endpoint`, lê o `.env.local` do ambiente de teste.

import 'dart:io';

import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_exception.dart';
import 'package:http/http.dart' as http;

Map<String, String> _readEnv(String path) {
  final file = File(path);
  if (!file.existsSync()) return const {};
  final out = <String, String>{};
  for (final line in file.readAsLinesSync()) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    var value = trimmed.substring(eq + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))) {
      value = value.substring(1, value.length - 1);
    }
    out[trimmed.substring(0, eq).trim()] = value;
  }
  return out;
}

Future<void> main(List<String> argv) async {
  String? valueOf(String flag) {
    final i = argv.indexOf(flag);
    return i != -1 && i + 1 < argv.length ? argv[i + 1] : null;
  }

  final env = _readEnv('tool/whatsapp_test/.env.local');
  final endpoint =
      valueOf('--endpoint') ?? 'http://127.0.0.1:${env['TEST_BRIDGE_PORT'] ?? '8787'}';
  final apiKey = valueOf('--key') ?? (env['BRIDGE_API_KEY'] ?? '');

  stdout.writeln('endpoint: $endpoint');
  if (apiKey.isEmpty) {
    stderr.writeln('sem BRIDGE_API_KEY — passe --key ou preencha .env.local');
    exit(2);
  }

  final client = WhatsAppBridgeClient(
    http: http.Client(),
    endpoint: endpoint,
    apiKey: apiKey,
  );

  try {
    final page = await client.fetchInbox(limit: 20);
    stdout.writeln('inbox: ${page.count} pendente(s)');
    for (final message in page.messages) {
      final phone = message.from;
      final masked =
          phone.length <= 4 ? phone : '***${phone.substring(phone.length - 4)}';
      stdout.writeln(
        '  [$masked] ${message.messageType} '
        '"${(message.content ?? '').replaceAll('\n', ' ')}" '
        'wamid=${message.wamid}',
      );
    }
    if (page.count == 0) {
      stdout.writeln('  (fila vazia — envie uma mensagem de teste)');
    }
    stdout.writeln('\nOK: o cliente do app falou com o bridge.');
  } on WhatsAppBridgeException catch (error) {
    stderr.writeln('falha do bridge: ${error.failure} ${error.message ?? ''}');
    exit(1);
  } catch (error) {
    stderr.writeln('falha inesperada: $error');
    exit(1);
  }
}
