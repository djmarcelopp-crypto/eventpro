import 'dart:async';

import 'package:eventpro/features/whatsapp/services/whatsapp_auto_sync.dart';
import 'package:flutter_test/flutter_test.dart';

/// D1 — Testes do controlador do timer de sincronização automática.
///
/// Usam `testWidgets` de propósito: o binding de teste fornece um relógio
/// falso nativo (`tester.pump(duration)` avança o tempo e dispara os timers),
/// então nenhum teste espera relógio real e não é preciso adicionar
/// `fake_async` como dependência direta de teste.
void main() {
  group('WhatsAppAutoSync — estado inicial', () {
    test('começa parado e sem ciclo em execução', () {
      final sync = WhatsAppAutoSync(onTick: () async {});

      expect(sync.isRunning, isFalse);
      expect(sync.isTicking, isFalse);

      sync.dispose();
    });

    test('intervalo padrão é de 30 segundos', () {
      final sync = WhatsAppAutoSync(onTick: () async {});

      expect(sync.interval, const Duration(seconds: 30));
      expect(WhatsAppAutoSync.defaultInterval, const Duration(seconds: 30));

      sync.dispose();
    });
  });

  group('WhatsAppAutoSync — agendamento', () {
    testWidgets('não dispara nada antes de start()', (tester) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
      );

      await tester.pump(const Duration(minutes: 5));

      expect(ticks, 0);

      sync.dispose();
    });

    testWidgets('não dispara antes de completar o intervalo', (tester) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
      );

      sync.start();
      await tester.pump(const Duration(milliseconds: 29999));

      expect(ticks, 0);

      sync.dispose();
    });

    testWidgets('dispara o primeiro ciclo ao completar o intervalo', (
      tester,
    ) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
      );

      sync.start();
      await tester.pump(const Duration(seconds: 30));

      expect(ticks, 1);

      sync.dispose();
    });

    testWidgets('dispara ciclos repetidos na periodicidade do intervalo', (
      tester,
    ) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
        interval: const Duration(seconds: 10),
      );

      sync.start();

      await tester.pump(const Duration(seconds: 10));
      expect(ticks, 1);

      await tester.pump(const Duration(seconds: 30));
      expect(ticks, 4);

      sync.dispose();
    });

    testWidgets('start() é idempotente e não cria timers paralelos', (
      tester,
    ) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
      );

      sync.start();
      sync.start();
      sync.start();

      await tester.pump(const Duration(seconds: 30));

      // Se houvesse timers paralelos, o contador seria maior que 1.
      expect(ticks, 1);

      sync.dispose();
    });
  });

  group('WhatsAppAutoSync — parada e liberação', () {
    testWidgets('stop() cancela novos ciclos', (tester) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
      );

      sync.start();
      await tester.pump(const Duration(seconds: 30));
      expect(ticks, 1);

      sync.stop();
      expect(sync.isRunning, isFalse);

      await tester.pump(const Duration(minutes: 5));
      expect(ticks, 1);
    });

    testWidgets('stop() é idempotente e permite um novo start()', (
      tester,
    ) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
      );

      sync.start();
      sync.stop();
      sync.stop(); // Não deve lançar.

      expect(sync.isRunning, isFalse);

      sync.start();
      await tester.pump(const Duration(seconds: 30));
      expect(ticks, 1);

      sync.dispose();
    });

    testWidgets('dispose() encerra o timer e não deixa ciclos residuais', (
      tester,
    ) async {
      var ticks = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          ticks++;
        },
      );

      sync.start();
      sync.dispose();

      await tester.pump(const Duration(minutes: 5));

      expect(ticks, 0);
      expect(sync.isRunning, isFalse);
    });
  });

  group('WhatsAppAutoSync — guarda de reentrância', () {
    testWidgets('não sobrepõe ciclos quando o anterior ainda está em voo', (
      tester,
    ) async {
      var starts = 0;
      final gate = Completer<void>();
      final sync = WhatsAppAutoSync(
        onTick: () {
          starts++;
          return gate.future;
        },
      );

      sync.start();
      await tester.pump(const Duration(seconds: 30));

      expect(starts, 1);
      expect(sync.isTicking, isTrue);

      // Vários intervalos passam com o ciclo ainda pendente: nada novo inicia.
      await tester.pump(const Duration(minutes: 5));

      expect(starts, 1);

      gate.complete();
      await tester.pump();
      sync.dispose();
    });

    testWidgets('libera a guarda quando o ciclo lento finalmente termina', (
      tester,
    ) async {
      var starts = 0;
      final gate = Completer<void>();
      final sync = WhatsAppAutoSync(
        onTick: () {
          starts++;
          return gate.future;
        },
      );

      sync.start();
      await tester.pump(const Duration(seconds: 30));
      expect(starts, 1);

      gate.complete();
      await tester.pump();
      expect(sync.isTicking, isFalse);

      await tester.pump(const Duration(seconds: 30));
      expect(starts, 2);

      sync.dispose();
    });
  });

  group('WhatsAppAutoSync — erros', () {
    testWidgets('erro do onTick é roteado para onError e não escapa', (
      tester,
    ) async {
      final errors = <Object>[];
      final sync = WhatsAppAutoSync(
        onTick: () async => throw StateError('falha simulada'),
        onError: (error, _) => errors.add(error),
      );

      sync.start();
      await tester.pump(const Duration(seconds: 30));

      expect(errors, hasLength(1));
      expect(errors.single, isA<StateError>());
      expect(sync.isTicking, isFalse);

      sync.dispose();
    });

    testWidgets('o timer segue vivo após um erro (guarda é liberada)', (
      tester,
    ) async {
      final errors = <Object>[];
      final sync = WhatsAppAutoSync(
        onTick: () async => throw StateError('falha simulada'),
        onError: (error, _) => errors.add(error),
      );

      sync.start();
      await tester.pump(const Duration(seconds: 90));

      expect(errors, hasLength(3));

      sync.dispose();
    });

    testWidgets('erro sem onError é absorvido sem derrubar o timer', (
      tester,
    ) async {
      var starts = 0;
      final sync = WhatsAppAutoSync(
        onTick: () async {
          starts++;
          throw StateError('falha simulada');
        },
      );

      sync.start();
      await tester.pump(const Duration(seconds: 90));

      expect(starts, 3);
      expect(sync.isRunning, isTrue);

      sync.dispose();
    });
  });
}
