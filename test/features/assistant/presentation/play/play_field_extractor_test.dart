import 'package:eventpro/features/assistant/presentation/play/play_field_extractor.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P3 — `PlayFieldExtractor` é a **movimentação literal** do antigo
/// `PlayLocalPipeline._extractFields` e dos helpers privados que só ele usava
/// (`_extractEquipmentSearch`, `_isEquipmentSearchPrefix`, `_isEquipmentArticle`,
/// `_hasAggregateEquipmentCue`, `_contextStopwords`).
///
/// A suíte trava o contrato do extrator — campos rotulados, heurísticas de texto
/// e o termo de busca de equipamento do C5.11 — e fecha com uma prova de que o
/// pipeline continua alimentando a memória de contexto com esse resultado.
void main() {
  const extractor = PlayFieldExtractor();

  Map<String, Object?> extract(String text) => extractor.extract(text);

  group('CP-P3 — extrator: campos rotulados', () {
    test('1 extrai todos os rótulos conhecidos', () {
      final fields = extract(
        'Cliente: Ana; Evento: Festa; Local: Rancho; Data: 2026-08-23; '
        'Horário: 20:00; Energia: 5kVA; Montagem: 8h; Equipe: Norte; '
        'Convidados: 100; Responsável: João; Estrutura: Palco; Fase: montagem',
      );

      expect(fields['client'], 'Ana');
      expect(fields['event'], 'Festa');
      expect(fields['venue'], 'Rancho');
      expect(fields['date'], '2026-08-23');
      expect(fields['time'], '20:00');
      expect(fields['power'], '5kVA');
      expect(fields['setup'], '8h');
      expect(fields['team'], 'Norte');
      expect(fields['audience'], '100');
      expect(fields['owner'], 'João');
      expect(fields['structure'], 'Palco');
      expect(fields['phase'], 'montagem');
    });

    test('2 aceita o separador "=" e o rótulo em inglês', () {
      final fields = extract('client = Beta; venue = Salão; time = 22:00');

      expect(fields['client'], 'Beta');
      expect(fields['venue'], 'Salão');
      expect(fields['time'], '22:00');
    });

    test('3 valor vazio ou só espaços não vira campo', () {
      final fields = extract('Cliente: ; Evento:   ');

      expect(fields.containsKey('client'), isFalse);
      expect(fields.containsKey('event'), isFalse);
    });
  });

  group('CP-P3 — extrator: C5.11 termo de equipamento', () {
    test('4 termo específico antes da dica de status é extraído', () {
      final fields = extract('o QSC 12.2 está disponível?');

      expect(fields['equipmentSearch'], 'qsc 12.2');
    });

    test('5 pergunta agregada nunca vira termo de busca', () {
      for (final text in const [
        'quais equipamentos estão disponíveis?',
        'quantos equipamentos estão em manutenção?',
        'tem algum equipamento livre?',
        'listar equipamentos disponíveis',
        'todos os equipamentos em uso',
      ]) {
        expect(
          extract(text).containsKey('equipmentSearch'),
          isFalse,
          reason: 'agregado não deve virar busca: "$text"',
        );
      }
    });

    test('6 artigo solto antes do status não vira termo', () {
      // "o está disponível?" → o único token é artigo → nada a buscar.
      final fields = extract('o está disponível?');

      expect(fields.containsKey('equipmentSearch'), isFalse);
    });

    test('7 sem dica de status não há termo de busca', () {
      final fields = extract('o QSC 12.2 é bom');

      expect(fields.containsKey('equipmentSearch'), isFalse);
    });
  });

  group('CP-P3 — extrator: heurísticas de texto', () {
    test('8 flags booleanas', () {
      expect(extract('energia pendente')['energiaPendente'], isTrue);
      expect(extract('sem equipe')['equipePendente'], isTrue);
      expect(extract('equipe incompleta')['equipeIncompleta'], isTrue);
      expect(extract('local confirmado')['localConfirmado'], isTrue);
      expect(extract('cronograma apertado')['cronogramaApertado'], isTrue);
      expect(extract('cliente aguardando')['clienteAguardando'], isTrue);
    });

    test('9 risco crítico marca as duas chaves', () {
      final fields = extract('risco crítico no evento');

      expect(fields['critical'], isTrue);
      expect(fields['riscoCritico'], isTrue);
    });

    test('10 lista de eventos de hoje', () {
      final fields = extract('eventos hoje: Festa Alfa; Festa Beta');

      expect(fields['eventsToday'], ['Festa Alfa', 'Festa Beta']);
    });

    test('11 contagem de eventos ativos', () {
      final fields = extract('eventos ativos: 3');

      expect(fields['activeEvents'], 3);
    });

    test('12 tipo de evento por palavra', () {
      expect(extract('vip')['eventType'], 'vip');
      expect(extract('corporativo')['eventType'], 'corporativo');
      expect(extract('evento')['eventType'], 'evento');
    });

    test('13 notas de equipamento', () {
      expect(extract('led')['notes'], 'led');
      expect(extract('gerador')['notes'], 'gerador');
    });
  });

  group('CP-P3 — extrator: heurística de cliente', () {
    test('14 primeiro token após "cliente" vira cliente', () {
      expect(extract('cliente Ana')['client'], 'Ana');
    });

    test('15 stopword não vira cliente', () {
      final fields = extract('cliente de');

      expect(fields.containsKey('client'), isFalse);
    });

    test('16 rótulo explícito vence a heurística', () {
      // Sem o rótulo, "cliente Ana" viraria o cliente pela heurística; com ele,
      // o valor rotulado é o único registrado.
      expect(extract('Cliente: Beta; cliente Ana')['client'], 'Beta');
    });
  });

  group('CP-P3 — extrator: contrato', () {
    test('17 texto vazio não inventa nada', () {
      expect(extract(''), isEmpty);
    });

    test('18 é determinístico e não guarda estado entre chamadas', () {
      const text = 'Cliente: Ana; Evento: Festa';

      final first = extract(text);
      final second = extract(text);

      expect(first, equals(second));
      expect(identical(first, second), isFalse);
    });
  });

  group('CP-P3 — equivalência pela ponta (PlayLocalPipeline)', () {
    final now = DateTime.utc(2026, 8, 23, 12);

    PlayLocalPipeline pipeline() => PlayLocalPipeline(
      capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true),
      clock: () => now,
    );

    test('19 o pipeline segue alimentando a memória de contexto', () async {
      final result = await pipeline().process('Evento: Alpha; Equipe: Norte');

      expect(result.contextMemory, isNotNull);
      expect(result.contextMemory!.entities, isNotEmpty);
      expect(
        result.contextMemory!.entities.any((e) => e.contains('Alpha')),
        isTrue,
      );
    });

    test('20 turno casual continua sem campos e sem quebrar', () async {
      final result = await pipeline().process('bom dia');

      expect(result.replyText, isNotEmpty);
    });
  });
}
