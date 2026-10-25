import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_onboarding_state.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_config.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_result.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_session_info.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_onboarding_screen.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_registration_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/whatsapp/onboarding/providers/whatsapp_onboarding_providers.dart';

class _StubNotifier extends WhatsAppOnboardingNotifier {
  _StubNotifier(this.initial);

  final WhatsAppOnboardingState initial;
  int startCalls = 0;
  int planCalls = 0;
  String? lastConfirmation;

  @override
  WhatsAppOnboardingState build() => initial;

  @override
  Future<void> start() async {
    startCalls++;
  }

  @override
  Future<void> requestPlan({required String pin}) async {
    planCalls++;
  }

  @override
  void updateConfirmation(String typed) {
    lastConfirmation = typed;
  }
}

Future<_StubNotifier> _pump(
  WidgetTester tester, {
  WhatsAppOnboardingState state = const WhatsAppOnboardingState(),
  WhatsAppSignupConfig config = const WhatsAppSignupConfig(
    appId: '1061129130067263',
    configId: '1122334455667788',
  ),
  WhatsAppRegistrationGuard guard = const WhatsAppRegistrationGuard(
    buildAllowsRegistration: false,
  ),
}) async {
  late _StubNotifier notifier;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        whatsappSignupConfigProvider.overrideWithValue(config),
        whatsappRegistrationGuardProvider.overrideWithValue(guard),
        whatsappOnboardingControllerProvider.overrideWith(() {
          notifier = _StubNotifier(state);
          return notifier;
        }),
      ],
      child: const MaterialApp(home: WhatsAppOnboardingScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return notifier;
}

const _session = WhatsAppSignupSessionInfo(
  wabaId: '1804723044302346',
  phoneNumberId: '1287165577816965',
  businessId: '2272243830260561',
  isOnBizApp: true,
);

void main() {
  group('D1.2 — tela de Embedded Signup', () {
    testWidgets('sem config mostra aviso e não abre o diálogo', (tester) async {
      await _pump(
        tester,
        config: const WhatsAppSignupConfig(appId: '', configId: ''),
      );

      expect(
        find.byKey(const Key('whatsapp_signup_not_configured')),
        findsOneWidget,
      );
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('whatsapp_signup_start')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('com config o diálogo pode ser aberto', (tester) async {
      final notifier = await _pump(tester);

      final button = find.byKey(const Key('whatsapp_signup_start'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(notifier.startCalls, 1);
    });

    testWidgets('registro bloqueado por padrão, com motivo explícito',
        (tester) async {
      await _pump(tester);

      final warning = find.byKey(const Key('whatsapp_register_build_blocked'));
      await tester.ensureVisible(warning);
      expect(warning, findsOneWidget);

      final button = tester.widget<FilledButton>(
        find.byKey(const Key('whatsapp_register_button')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('mostra os ativos autorizados quando há sessionInfo',
        (tester) async {
      await _pump(
        tester,
        state: const WhatsAppOnboardingState(
          phase: WhatsAppOnboardingPhase.readyToSubmit,
          sessionInfo: _session,
          registrationRejection: 'build_flag_off',
        ),
      );

      expect(find.text('1804723044302346'), findsOneWidget);
      expect(find.text('1287165577816965'), findsOneWidget);
      expect(find.text('sim'), findsOneWidget);
    });

    testWidgets('plano do servidor é exibido sem token', (tester) async {
      await _pump(
        tester,
        state: const WhatsAppOnboardingState(
          phase: WhatsAppOnboardingPhase.planReady,
          sessionInfo: _session,
          registrationRejection: 'build_flag_off',
          plan: [
            WhatsAppOnboardingStep(
              stage: 'exchange',
              ok: true,
              status: 200,
            ),
            WhatsAppOnboardingStep(
              stage: 'register',
              ok: false,
              status: 400,
              code: '100',
            ),
          ],
        ),
      );

      expect(
        find.byKey(const Key('whatsapp_signup_plan_list')),
        findsOneWidget,
      );
      expect(find.textContaining('exchange'), findsOneWidget);
      expect(find.textContaining('register'), findsOneWidget);
      expect(find.textContaining('access_token'), findsNothing);
    });

    testWidgets('falha de Coexistence aparece com o motivo certo',
        (tester) async {
      await _pump(
        tester,
        state: const WhatsAppOnboardingState(
          phase: WhatsAppOnboardingPhase.failed,
          failure: WhatsAppSignupFailure.notOnBusinessApp,
        ),
      );

      expect(
        find.textContaining('não está no WhatsApp Business App'),
        findsOneWidget,
      );
    });

    testWidgets('digitar confirmação errada mantém registro desabilitado',
        (tester) async {
      final notifier = await _pump(
        tester,
        guard: const WhatsAppRegistrationGuard(
          buildAllowsRegistration: true,
          expectedPhoneNumberId: '1287165577816965',
        ),
        state: const WhatsAppOnboardingState(
          phase: WhatsAppOnboardingPhase.readyToSubmit,
          sessionInfo: _session,
          registrationRejection: 'confirmation_mismatch',
        ),
      );

      final field = find.byKey(const Key('whatsapp_register_confirmation'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'registrar');
      await tester.pumpAndSettle();

      expect(notifier.lastConfirmation, 'registrar');
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('whatsapp_register_button')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('PIN inválido desabilita o botão de plano', (tester) async {
      await _pump(
        tester,
        state: const WhatsAppOnboardingState(
          phase: WhatsAppOnboardingPhase.readyToSubmit,
          sessionInfo: _session,
          registrationRejection: 'build_flag_off',
        ),
      );

      final pin = find.byKey(const Key('whatsapp_signup_pin'));
      await tester.ensureVisible(pin);
      await tester.enterText(pin, '123');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('exatamente 6 dígitos'),
        findsOneWidget,
      );
      final plan = tester.widget<OutlinedButton>(
        find.byKey(const Key('whatsapp_signup_plan')),
      );
      expect(plan.onPressed, isNull);
    });
  });
}
