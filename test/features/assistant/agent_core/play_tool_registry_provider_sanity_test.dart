// FASE 4D — sanidade do catálogo enviado ao provider.
//
// O provider (OpenAI/DeepSeek) rejeita o request inteiro — ou ignora o canal de
// ferramentas — quando `tools` contém nome duplicado ou fora do padrão
// `^[a-zA-Z0-9_-]{1,64}$`. Como o Agent Core monta `tools` a partir do catálogo,
// uma duplicata nunca se manifesta como "tool errada": ela vira o sintoma
// silencioso de "o modelo não escolheu nenhuma ferramenta". Este teste fecha
// essa porta.
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:flutter_test/flutter_test.dart';

final RegExp _validName = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

void main() {
  group('FASE 4D — catálogo é aceitável pelo provider', () {
    test('nenhum wireName duplicado', () {
      final seen = <String, int>{};
      for (final tool in PlayToolRegistry.tools) {
        seen[tool.wireName] = (seen[tool.wireName] ?? 0) + 1;
      }
      final duplicates = {
        for (final entry in seen.entries)
          if (entry.value > 1) entry.key: entry.value,
      };
      expect(
        duplicates,
        isEmpty,
        reason: 'nomes duplicados fazem o provider rejeitar o request inteiro',
      );
    });

    test('todo wireName cabe no padrão do provider', () {
      for (final tool in PlayToolRegistry.tools) {
        expect(
          _validName.hasMatch(tool.wireName),
          isTrue,
          reason: 'nome inválido para o provider: "${tool.wireName}"',
        );
      }
    });

    test('nenhum id de catálogo duplicado', () {
      final ids = [for (final tool in PlayToolRegistry.tools) tool.id];
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('os schemas não usam palavras-chave que o provider rejeita', () {
      // Um `parameters` que não seja um objeto, ou `properties` que não seja um
      // mapa, invalida a ferramenta no provider.
      for (final tool in PlayToolRegistry.tools) {
        final parameters = tool.parameters;
        if (parameters.isEmpty) continue;
        expect(parameters['type'], 'object', reason: tool.wireName);
        final properties = parameters['properties'];
        if (properties == null) continue;
        expect(properties, isA<Map>(), reason: tool.wireName);
        for (final entry in (properties as Map).entries) {
          expect(entry.value, isA<Map>(), reason: '${tool.wireName}.${entry.key}');
        }
      }
    });
  });
}
