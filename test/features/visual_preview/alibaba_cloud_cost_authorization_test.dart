import 'dart:convert';
import 'dart:io';

import 'package:eventpro/features/visual_preview/data/alibaba_cloud_cost_authorization.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regras de custo e de proteção do arquivo de credenciais.
///
/// Nenhum teste aqui toca a rede: o que se valida é a *decisão* de autorizar,
/// a leitura do valor da flag e a blindagem do arquivo local de ambiente.
void main() {
  group('AlibabaCloudCostAuthorization — autorização explícita de custo', () {
    test('só o valor exato "true" autoriza', () {
      expect(EnvAlibabaCloudCostAuthorization.parse('true'), isTrue);
      expect(EnvAlibabaCloudCostAuthorization.parse('TRUE'), isTrue);
      expect(EnvAlibabaCloudCostAuthorization.parse(' true '), isTrue);
    });

    test('qualquer outro valor mantém a autorização negada', () {
      for (final raw in <String?>[
        null,
        '',
        '   ',
        'false',
        'FALSE',
        '1',
        'yes',
        'sim',
        'COLE_AQUI',
        'enabled',
      ]) {
        expect(
          EnvAlibabaCloudCostAuthorization.parse(raw),
          isFalse,
          reason: 'não pode autorizar gasto: "$raw"',
        );
      }
    });

    test('a implementação negada nunca autoriza', () {
      const denied = DeniedAlibabaCloudCostAuthorization();
      expect(denied.isAuthorized, isFalse);
    });

    test('o ambiente de teste não autoriza custo por padrão', () {
      // Garante que a suíte roda sem a flag: nenhum teste pode disparar gasto.
      const env = EnvAlibabaCloudCostAuthorization();
      expect(
        env.isAuthorized,
        isFalse,
        reason: 'a suíte de testes deve rodar com custo NEGADO',
      );
    });
  });

  group('Arquivo de credenciais — fora do controle de versão', () {
    final gitignore = File('.gitignore');
    final example = File('env.alibaba.json.example');

    test('o .gitignore cobre o arquivo de credenciais e o .example é versionável',
        () {
      // A regra é textual de propósito: se alguém afrouxar o .gitignore, o
      // teste quebra antes de a chave real ser commitada.
      expect(
        gitignore.existsSync(),
        isTrue,
        reason: 'sem .gitignore não há garantia de não vazamento',
      );
      final rules = gitignore.readAsLinesSync();
      expect(
        rules.any((l) => l.trim() == 'env.alibaba.json'),
        isTrue,
        reason: 'env.alibaba.json precisa estar explicitamente ignorado',
      );
      expect(
        rules.any((l) => l.trim() == 'env.*.json'),
        isTrue,
        reason: 'rede de segurança para futuros arquivos de ambiente locais',
      );
      expect(
        rules.any((l) => l.trim() == '!env.*.json.example'),
        isTrue,
        reason: 'os modelos .example continuam versionados',
      );
    });

    test('o modelo .example não carrega segredo real', () {
      expect(example.existsSync(), isTrue);
      final Map<String, dynamic> model =
          jsonDecode(example.readAsStringSync()) as Map<String, dynamic>;
      expect(model['ALIBABA_CLOUD_API_KEY'], isEmpty);
      expect(model['ALIBABA_CLOUD_WORKSPACE_ID'], isEmpty);
      expect(model['ALIBABA_CLOUD_PAID_GENERATION'], 'false');
      expect(model['ALIBABA_CLOUD_REGION'], 'ap-southeast-1');
    });

    test('o arquivo local tem as quatro chaves esperadas', () {
      final local = File('env.alibaba.json');
      if (!local.existsSync()) {
        // Ausente é um estado válido: o app falha fechado no mock conceitual.
        return;
      }
      final Map<String, dynamic> data =
          jsonDecode(local.readAsStringSync()) as Map<String, dynamic>;
      for (final key in const [
        'ALIBABA_CLOUD_API_KEY',
        'ALIBABA_CLOUD_WORKSPACE_ID',
        'ALIBABA_CLOUD_REGION',
        'ALIBABA_CLOUD_PAID_GENERATION',
      ]) {
        expect(data.containsKey(key), isTrue, reason: 'falta a chave $key');
      }
    });

    test('a credencial Alibaba não vaza para o env.beta.json', () {
      // Fonte única de verdade: as chaves do provedor de imagem vivem só no
      // arquivo dedicado. Se reaparecerem no env.beta.json há dois lugares
      // para a mesma chave — e um deles pode acabar versionado.
      for (final name in const ['env.beta.json', 'env.beta.json.example']) {
        final file = File(name);
        if (!file.existsSync()) {
          continue;
        }
        final Map<String, dynamic> data =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        for (final key in const [
          'ALIBABA_CLOUD_API_KEY',
          'ALIBABA_CLOUD_WORKSPACE_ID',
          'ALIBABA_CLOUD_REGION',
        ]) {
          expect(
            data.containsKey(key),
            isFalse,
            reason: '$name não deve conter $key (use env.alibaba.json)',
          );
        }
      }
    });

    test('as chaves do arquivo batem com os defines lidos pelo código', () {
      // Este é o enlace que uma renomeação silenciosa quebraria: se o arquivo
      // passar a usar outro nome, o app nunca vê a credencial e cai no mock
      // sem nenhum erro — o pior modo de falha possível.
      final expected = <String, String>{
        LocalAlibabaCloudSecretProvider.apiKeyDefineName: 'string',
        EnvAlibabaCloudVisualConfigResolver.workspaceDefineName: 'string',
        EnvAlibabaCloudVisualConfigResolver.regionDefineName: 'string',
        EnvAlibabaCloudCostAuthorization.flagName: 'string',
      };

      for (final name in const [
        'env.alibaba.json.example',
        'env.alibaba.json',
      ]) {
        final file = File(name);
        if (!file.existsSync()) {
          continue;
        }
        final Map<String, dynamic> data =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        for (final entry in expected.entries) {
          expect(
            data.containsKey(entry.key),
            isTrue,
            reason: '$name precisa conter a chave ${entry.key}',
          );
          expect(
            data[entry.key],
            isA<String>(),
            reason: 'todo define precisa ser string (o arquivo vira '
                'String.fromEnvironment): ${entry.key}',
          );
        }
        // Nada de chave extra que o código não leia (erro de digitação).
        for (final key in data.keys) {
          if (key.startsWith('_')) {
            continue; // comentário do modelo
          }
          expect(
            expected.containsKey(key),
            isTrue,
            reason: '$name tem chave que o código não lê: $key',
          );
        }
      }
    });
  });
}
