import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';

void main() {
  group('AI Orchestrator C1 — date resolution in PLAY pipeline', () {
    final now = DateTime.utc(2026, 7, 23, 20); // Thursday.
    DateTime clock() => now;

    test('capability off → no date resolution VM', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayDateResolution: false,
      );
      final result = await PlayLocalPipeline(
        capabilities: caps,
        clock: clock,
      ).process('Como está minha agenda amanhã?');

      expect(result.dateResolution, isNull);
    });

    test('resolves relative date and exposes single date', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      ).process('Como está minha agenda amanhã?');

      final vm = result.dateResolution;
      expect(vm, isNotNull);
      expect(vm!.enabled, isTrue);
      expect(vm.kind, 'single');
      expect(vm.dateFrom, '2026-07-24');
      expect(vm.dateTo, '2026-07-24');
      expect(vm.resolved, isTrue);
    });

    test('resolves window phrase and exposes window', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      ).process('Quais eventos tenho na próxima semana?');

      final vm = result.dateResolution;
      expect(vm, isNotNull);
      expect(vm!.kind, 'window');
      expect(vm.dateFrom, '2026-07-27'); // Monday.
      expect(vm.dateTo, '2026-08-02'); // Sunday.
      expect(vm.resolved, isTrue);
    });

    test('no date reference → empty resolution, reply unaffected', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      ).process('Qual cliente precisa de atenção?');

      final vm = result.dateResolution;
      expect(vm, isNotNull);
      expect(vm!.resolved, isFalse);
      expect(vm.empty, isTrue);
      expect(result.replyText, isNotEmpty);
    });

    test('absolute date resolves to a single day', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      ).process('O evento de 15/08/2026 está pronto?');

      final vm = result.dateResolution;
      expect(vm, isNotNull);
      expect(vm!.kind, 'single');
      expect(vm.dateFrom, '2026-08-15');
    });

    test('result stays read-only (never alters ERP)', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      ).process('Como está minha agenda amanhã?');

      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
    });
  });
}
