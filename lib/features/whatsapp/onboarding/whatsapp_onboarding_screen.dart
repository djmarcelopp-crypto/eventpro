import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_page_header.dart';
import 'models/whatsapp_onboarding_state.dart';
import 'models/whatsapp_signup_result.dart';
import 'whatsapp_registration_guard.dart';
import 'providers/whatsapp_onboarding_providers.dart';

/// D1.2 — tela de conexão do número via Embedded Signup (Coexistence).
///
/// A tela **não registra nada por padrão**. Ela conduz o onboarding em modo
/// planejamento e mantém o botão de registro real desabilitado até que as três
/// travas de [WhatsAppRegistrationGuard] sejam satisfeitas — inclusive a
/// compilação com `--dart-define=WHATSAPP_ALLOW_REGISTER=true`.
class WhatsAppOnboardingScreen extends ConsumerStatefulWidget {
  const WhatsAppOnboardingScreen({super.key});

  static const _maxContentWidth = 760.0;

  @override
  ConsumerState<WhatsAppOnboardingScreen> createState() =>
      _WhatsAppOnboardingScreenState();
}

class _WhatsAppOnboardingScreenState
    extends ConsumerState<WhatsAppOnboardingScreen> {
  final _pinController = TextEditingController();
  final _confirmationController = TextEditingController();

  @override
  void dispose() {
    _pinController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  String? _pinError() {
    final pin = _pinController.text.trim();
    if (pin.isEmpty) return null;
    return RegExp(r'^\d{6}$').hasMatch(pin)
        ? null
        : 'O PIN precisa ter exatamente 6 dígitos.';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(whatsappOnboardingControllerProvider);
    final notifier = ref.read(whatsappOnboardingControllerProvider.notifier);
    final config = ref.watch(whatsappSignupConfigProvider);
    final guard = ref.watch(whatsappRegistrationGuardProvider);

    return Scaffold(
      appBar: const AppPageHeader(
        title: 'Conectar WhatsApp',
        forceBack: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: WhatsAppOnboardingScreen._maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StatusCard(state: state),
                const SizedBox(height: 16),
                _StepCard(
                  title: '1. Abrir o Embedded Signup',
                  description:
                      'Abre o diálogo oficial da Meta. O número continua '
                      'funcionando no WhatsApp Business App durante todo o '
                      'processo — é o modo Coexistence.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!config.isReady)
                        const _InlineWarning(
                          key: Key('whatsapp_signup_not_configured'),
                          message:
                              'Embedded Signup sem configuração neste build '
                              '(WHATSAPP_SIGNUP_APP_ID / '
                              'WHATSAPP_SIGNUP_CONFIG_ID).',
                        ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        key: const Key('whatsapp_signup_start'),
                        onPressed: config.isReady && !state.isBusy
                            ? () => notifier.start()
                            : null,
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: const Text('Abrir diálogo da Meta'),
                      ),
                    ],
                  ),
                ),
                if (state.sessionInfo != null) ...[
                  const SizedBox(height: 16),
                  _SessionCard(state: state),
                ],
                if (state.plan != null) ...[
                  const SizedBox(height: 16),
                  _PlanCard(steps: state.plan!),
                ],
                const SizedBox(height: 16),
                _StepCard(
                  title: '2. Planejar (nada é executado)',
                  description:
                      'Envia código, WABA e número para o servidor em modo '
                      'planejamento. Nenhuma chamada de registro é feita.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('whatsapp_signup_pin'),
                        controller: _pinController,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'PIN de verificação em duas etapas',
                          helperText: '6 dígitos. Usado apenas no servidor.',
                          errorText: _pinError(),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('whatsapp_signup_plan'),
                        onPressed: state.canRequestPlan && _pinError() == null
                            ? () => notifier.requestPlan(
                                pin: _pinController.text.trim(),
                              )
                            : null,
                        icon: const Icon(Icons.checklist, size: 18),
                        label: const Text('Ver plano'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _RegistrationCard(
                  state: state,
                  guard: guard,
                  confirmationController: _confirmationController,
                  pinController: _pinController,
                  onConfirmationChanged: notifier.updateConfirmation,
                  onRegister: () => notifier.registerRealtime(
                    typedConfirmation: _confirmationController.text.trim(),
                    pin: _pinController.text.trim(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});

  final WhatsAppOnboardingState state;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (state.phase) {
      WhatsAppOnboardingPhase.idle => (AppColors.secondaryText, 'Não iniciado'),
      WhatsAppOnboardingPhase.awaitingReturn => (
        AppColors.primary,
        'Aguardando retorno da Meta…',
      ),
      WhatsAppOnboardingPhase.readyToSubmit => (
        AppColors.success,
        'Retorno validado — pronto para planejar',
      ),
      WhatsAppOnboardingPhase.submitting => (AppColors.primary, 'Enviando…'),
      WhatsAppOnboardingPhase.planReady => (
        AppColors.success,
        'Plano recebido — nada foi registrado',
      ),
      WhatsAppOnboardingPhase.failed => (AppColors.error, 'Falhou'),
    };

    final failure = state.failure;
    return Card(
      child: ListTile(
        key: const Key('whatsapp_signup_status'),
        leading: Icon(Icons.circle, size: 12, color: color),
        title: Text(label, style: AppTextStyles.bodyMedium),
        subtitle: failure == null
            ? null
            : Text(
                _failureMessage(failure),
                style: AppTextStyles.caption.copyWith(color: AppColors.error),
              ),
      ),
    );
  }

  static String _failureMessage(WhatsAppSignupFailure failure) {
    return switch (failure) {
      WhatsAppSignupFailure.invalidState =>
        'Retorno inválido ou expirado (state). Recomece o processo.',
      WhatsAppSignupFailure.missingCode =>
        'O diálogo foi cancelado ou não devolveu o código.',
      WhatsAppSignupFailure.invalidSession =>
        'O retorno da Meta veio incompleto. Nada foi enviado ao servidor.',
      WhatsAppSignupFailure.notOnBusinessApp =>
        'Este número não está no WhatsApp Business App: sem Coexistence, o '
            'registro seria destrutivo. Processo interrompido.',
      WhatsAppSignupFailure.launchFailed =>
        'Não foi possível abrir a autorização no navegador. Tente novamente.',
    };
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.state});

  final WhatsAppOnboardingState state;

  @override
  Widget build(BuildContext context) {
    final info = state.sessionInfo!;
    return _StepCard(
      title: 'Ativos autorizados',
      description: 'Lidos do retorno da Meta, não digitados.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _kv('WABA', info.wabaId),
          _kv('Número (ID)', info.phoneNumberId),
          if (info.businessId != null) _kv('Portfólio', info.businessId!),
          _kv(
            'WhatsApp Business App',
            info.isOnBizApp == null
                ? 'não informado'
                : (info.isOnBizApp! ? 'sim' : 'não'),
          ),
        ],
      ),
    );
  }

  static Widget _kv(String key, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 190,
            child: Text(
              key,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ),
          Expanded(child: Text(value, style: AppTextStyles.bodyMedium)),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.steps});

  final List<WhatsAppOnboardingStep> steps;

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      title: 'Plano do servidor',
      description: 'Cada etapa e seu estado. Nenhum token é devolvido.',
      child: Column(
        key: const Key('whatsapp_signup_plan_list'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final step in steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    step.ok ? Icons.check_circle : Icons.cancel,
                    size: 16,
                    color: step.ok ? AppColors.success : AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${step.stage}'
                      '${step.status != null ? ' · HTTP ${step.status}' : ''}'
                      '${step.code != null ? ' · ${step.code}' : ''}'
                      '${step.message != null ? ' · ${step.message}' : ''}',
                      style: AppTextStyles.caption,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({
    required this.state,
    required this.guard,
    required this.confirmationController,
    required this.pinController,
    required this.onConfirmationChanged,
    required this.onRegister,
  });

  final WhatsAppOnboardingState state;
  final WhatsAppRegistrationGuard guard;
  final TextEditingController confirmationController;
  final TextEditingController pinController;
  final ValueChanged<String> onConfirmationChanged;
  final Future<bool> Function() onRegister;

  @override
  Widget build(BuildContext context) {
    final rejection = state.registrationRejection;
    final blocked = rejection != null;
    // O botão só existe habilitado quando TODAS as condições valem: build
    // armado, número conferido, confirmação aceita e retorno já validado.
    final phaseAllows = state.phase == WhatsAppOnboardingPhase.readyToSubmit ||
        state.phase == WhatsAppOnboardingPhase.planReady;
    final canAttempt = !blocked &&
        guard.isBuildArmed &&
        phaseAllows &&
        !state.isRegistering &&
        !state.isBusy;

    return _StepCard(
      title: '3. Registro real (bloqueado por padrão)',
      description:
          'Esta é a única ação que altera o número na Meta. Só fica '
          'disponível com o build compilado para permitir registro, a '
          'confirmação digitada e o número esperado conferido.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!guard.isBuildArmed)
            const _InlineWarning(
              key: Key('whatsapp_register_build_blocked'),
              message:
                  'Este build não permite registro real '
                  '(WHATSAPP_ALLOW_REGISTER ausente). Nenhuma ação aqui altera '
                  'o número.',
            ),
          if (blocked) ...[
            const SizedBox(height: 8),
            Text(
              _reasonMessage(rejection),
              key: const Key('whatsapp_register_reason'),
              style: AppTextStyles.caption.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const Key('whatsapp_register_confirmation'),
            controller: confirmationController,
            onChanged: onConfirmationChanged,
            decoration: InputDecoration(
              labelText:
                  'Digite ${WhatsAppRegistrationGuard.requiredConfirmation} '
                  'para liberar',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('whatsapp_register_button'),
            onPressed: canAttempt
                ? () async {
                    await onRegister();
                  }
                : null,
            icon: const Icon(Icons.lock_open, size: 18),
            label: const Text('Registrar número'),
          ),
        ],
      ),
    );
  }

  static String _reasonMessage(String reason) {
    return switch (reason) {
      'build_flag_off' =>
        'Registro bloqueado: o build não foi compilado com '
            'WHATSAPP_ALLOW_REGISTER=true.',
      'confirmation_mismatch' =>
        'Digite exatamente '
            '${WhatsAppRegistrationGuard.requiredConfirmation} para liberar.',
      'phone_number_mismatch' =>
        'O número autorizado não é o número esperado. Nada será registrado.',
      _ => 'Registro bloqueado.',
    };
  }
}

class _InlineWarning extends StatelessWidget {
  const _InlineWarning({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber, size: 18, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: AppTextStyles.caption),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.title,
    required this.description,
    required this.child,
  });

  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppTextStyles.titleMedium),
            const SizedBox(height: 4),
            Text(
              description,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
