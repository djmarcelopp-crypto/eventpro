import 'package:eventpro/features/assistant/models/assistant_integration_mode.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AssistantCapabilities', () {
    test('localDefaults enables planning and disables all execution', () {
      final caps = AssistantCapabilities.localDefaults();
      expect(caps.integrationMode, AssistantIntegrationMode.none);
      expect(caps.canPlanCreateEvent, isTrue);
      expect(caps.canPlanCreateQuote, isTrue);
      expect(caps.canPlanCheckSchedule, isTrue);
      expect(caps.canPlanCheckAvailability, isTrue);
      expect(caps.canPlanSearchClient, isTrue);
      expect(caps.canPlanLookupQuote, isFalse);
      expect(caps.canPlanSearchInventory, isFalse);
      expect(caps.canPlanSearchTeam, isFalse);

      expect(caps.canExecuteCreateEvent, isFalse);
      expect(caps.canExecuteCreateQuote, isFalse);
      expect(caps.canExecuteScheduleRead, isFalse);
      expect(caps.canExecuteAvailabilityRead, isFalse);
      expect(caps.canExecuteClientSearch, isFalse);
      expect(caps.canExecuteLookupQuote, isFalse);
      expect(caps.anyExecutionEnabled, isFalse);
      expect(caps.claimsErpIntegration, isFalse);

      expect(caps.canUseOCR, isFalse);
      expect(caps.canUseSpeech, isFalse);
      expect(caps.canUseVision, isFalse);
      expect(caps.canUseLLM, isFalse);
    });

    test(
      'copyWith can simulate future executors without enabling by default',
      () {
        final caps = AssistantCapabilities.localDefaults().copyWith(
          canExecuteCreateEvent: true,
          canPlanSearchClient: false,
        );
        expect(caps.canExecuteCreateEvent, isTrue);
        expect(caps.canPlanSearchClient, isFalse);
        expect(caps.canExecuteCreateQuote, isFalse);
        expect(caps.anyExecutionEnabled, isTrue);
      },
    );

    test('localReadIntegration enables only in-memory read executors', () {
      final caps = AssistantCapabilities.localReadIntegration();
      expect(caps.integrationMode, AssistantIntegrationMode.inMemory);
      expect(caps.canExecuteClientSearch, isTrue);
      expect(caps.canExecuteScheduleRead, isTrue);
      expect(caps.canExecuteAvailabilityRead, isTrue);
      expect(caps.canExecuteCreateEvent, isFalse);
      expect(caps.canExecuteCreateQuote, isFalse);
      expect(caps.anyWriteExecutionEnabled, isFalse);
      expect(caps.claimsErpIntegration, isFalse);
    });

    test(
      'canPlayLocalPhotoAttach default false; localPlayUi on; factory off',
      () {
        expect(const AssistantCapabilities().canPlayLocalPhotoAttach, isFalse);
        expect(
          AssistantCapabilities.localPlayLocalPhotoAttach()
              .canPlayLocalPhotoAttach,
          isFalse,
        );
        final ui = AssistantCapabilities.localPlayUi();
        expect(ui.canPlayLocalPhotoAttach, isTrue);
        final copied = ui.copyWith(canPlayLocalPhotoAttach: false);
        expect(copied.canPlayLocalPhotoAttach, isFalse);
        expect(copied == ui, isFalse);
        expect(copied.hashCode, isNot(ui.hashCode));
        final same = AssistantCapabilities.localPlayUi();
        expect(same, ui);
        expect(same.hashCode, ui.hashCode);
      },
    );

    test(
      'canPlayLocalSpeechInput default false; localPlayUi on; factory off',
      () {
        expect(const AssistantCapabilities().canPlayLocalSpeechInput, isFalse);
        expect(
          AssistantCapabilities.localPlayLocalSpeechInput()
              .canPlayLocalSpeechInput,
          isFalse,
        );
        final ui = AssistantCapabilities.localPlayUi();
        expect(ui.canPlayLocalSpeechInput, isTrue);
        final copied = ui.copyWith(canPlayLocalSpeechInput: false);
        expect(copied.canPlayLocalSpeechInput, isFalse);
        expect(copied == ui, isFalse);
        expect(copied.hashCode, isNot(ui.hashCode));
        final same = AssistantCapabilities.localPlayUi();
        expect(same, ui);
        expect(same.hashCode, ui.hashCode);
      },
    );

    test('canPlayModelOutputIntegrity default false; localPlayUi on', () {
      expect(
        const AssistantCapabilities().canPlayModelOutputIntegrity,
        isFalse,
      );
      expect(
        const AssistantCapabilities().canPlayModelOutputIntegrityDebug,
        isFalse,
      );
      final ui = AssistantCapabilities.localPlayUi();
      expect(ui.canPlayModelOutputIntegrity, isTrue);
      expect(ui.canPlayModelOutputIntegrityDebug, isFalse);
      final demo = AssistantCapabilities.localPlayUi(demoFriendly: true);
      expect(demo.canPlayModelOutputIntegrityDebug, isTrue);
      final off = AssistantCapabilities.localPlayUi(
        enableCognitivePanels: false,
      );
      expect(off.canPlayModelOutputIntegrity, isFalse);
      final copied = ui.copyWith(canPlayModelOutputIntegrity: false);
      expect(copied.canPlayModelOutputIntegrity, isFalse);
      expect(copied == ui, isFalse);
    });
  });
}
