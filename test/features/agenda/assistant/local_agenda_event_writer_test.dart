import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/assistant/local_agenda_event_writer.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';

final _start = DateTime(2026, 10, 10, 18);
final _end = DateTime(2026, 10, 10, 23);

AgendaBlock _block({
  String id = 'b1',
  String title = 'Aniversário',
  DateTime? start,
  DateTime? end,
}) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start ?? _start,
    end: end ?? _end,
    createdAt: _start,
    updatedAt: _start,
  );
}

void main() {
  group('CAMADA 2 — LocalAgendaEventWriter (grava e confere)', () {
    test('só confirma sucesso depois de reler o registro da persistência',
        () async {
      final persisted = <AgendaBlock>[];
      var reads = 0;
      final writer = LocalAgendaEventWriter(
        write: (draft) async {
          persisted.add(draft);
          return true;
        },
        readAll: () async {
          reads++;
          return List<AgendaBlock>.unmodifiable(persisted);
        },
      );

      final result = await writer.createEvent(
        title: '  Aniversário  ',
        start: _start,
        end: _end,
        notes: '  Local: Aurora  ',
      );

      expect(result.succeeded, isTrue);
      expect(reads, 1, reason: 'a verificação precisa reler a persistência');
      expect(persisted.single.title, 'Aniversário');
      expect(persisted.single.notes, 'Local: Aurora');
      expect(persisted.single.start, _start);
    });

    test('write recusado não vira sucesso', () async {
      final writer = LocalAgendaEventWriter(
        write: (_) async => false,
        readAll: () async => [_block()],
      );

      final result = await writer.createEvent(
        title: 'Aniversário',
        start: _start,
        end: _end,
      );

      expect(result.succeeded, isFalse);
      expect(result.failureReason, 'a agenda não confirmou a gravação');
    });

    test('exceção na gravação não vira sucesso', () async {
      final writer = LocalAgendaEventWriter(
        write: (_) async => throw StateError('banco fora do ar'),
        readAll: () async => [_block()],
      );

      final result = await writer.createEvent(
        title: 'Aniversário',
        start: _start,
        end: _end,
      );

      expect(result.succeeded, isFalse);
      expect(result.failureReason, isNotNull);
    });

    test('evento que não aparece na releitura não vira sucesso', () async {
      final writer = LocalAgendaEventWriter(
        write: (_) async => true,
        readAll: () async => const [],
      );

      final result = await writer.createEvent(
        title: 'Aniversário',
        start: _start,
        end: _end,
      );

      expect(result.succeeded, isFalse);
      expect(result.failureReason, contains('não apareceu na agenda'));
    });

    test('registro com horário diferente não conta como o evento criado',
        () async {
      final writer = LocalAgendaEventWriter(
        write: (_) async => true,
        readAll: () async => [_block(start: DateTime(2026, 10, 10, 19))],
      );

      final result = await writer.createEvent(
        title: 'Aniversário',
        start: _start,
        end: _end,
      );

      expect(result.succeeded, isFalse);
    });

    test('falha na releitura não vira sucesso', () async {
      final writer = LocalAgendaEventWriter(
        write: (_) async => true,
        readAll: () async => throw StateError('leitura falhou'),
      );

      final result = await writer.createEvent(
        title: 'Aniversário',
        start: _start,
        end: _end,
      );

      expect(result.succeeded, isFalse);
      expect(result.failureReason, contains('não foi possível confirmar'));
    });

    test('nunca declara alteração no mapa determinístico antes de gravar', () {
      const result = PlayAgendaEventWriteResult.failed('falhou');

      expect(result.succeeded, isFalse);
      expect(result.eventId, isNull);
    });

    test('devolve o registro relido como fonte da mensagem de sucesso',
        () async {
      final persisted = <AgendaBlock>[];
      final writer = LocalAgendaEventWriter(
        write: (draft) async {
          persisted.add(draft);
          return true;
        },
        readAll: () async => List<AgendaBlock>.unmodifiable(persisted),
      );

      final result = await writer.createEvent(
        title: 'Reunião com Daniella — aniversário de 1 ano',
        start: _start,
        end: _end,
        notes: 'Local: Escritório · Cliente: Daniella',
      );

      expect(result.succeeded, isTrue);
      expect(result.verified, isNotNull);
      expect(
        result.verified!.title,
        'Reunião com Daniella — aniversário de 1 ano',
      );
      expect(result.verified!.start, _start);
      expect(result.verified!.end, _end);
      expect(result.verified!.notes, 'Local: Escritório · Cliente: Daniella');
      expect(result.toDeterministicMap()['hasVerified'], isTrue);
    });

    test('sem gravação confirmada não existe payload verificado', () {
      const failed = PlayAgendaEventWriteResult.failed('falhou');

      expect(failed.verified, isNull);
      expect(failed.toDeterministicMap()['hasVerified'], isFalse);
    });
  });
}
