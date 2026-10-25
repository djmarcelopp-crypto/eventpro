import 'models/whatsapp_onboarding_state.dart';
import 'models/whatsapp_signup_result.dart';
import 'whatsapp_embedded_signup_flow.dart';
import 'whatsapp_registration_guard.dart';
import 'whatsapp_signup_launcher.dart';
import 'data/whatsapp_onboarding_client.dart';

/// D1.2 — orquestra a UI do Embedded Signup.
///
/// Concentra toda a decisão de fluxo fora do widget: o widget só mostra o
/// estado e chama métodos. Isso permite testar cancelamento, erro da Meta,
/// `state` forjado, expiração e a trava de registro sem montar a tela.
class WhatsAppOnboardingController {
  WhatsAppOnboardingController({
    required this.flow,
    required this.launcher,
    required this.client,
    required this.guard,
    required this.onStateChanged,
    WhatsAppOnboardingState initial = const WhatsAppOnboardingState(),
  }) : _state = initial;

  final WhatsAppEmbeddedSignupFlow flow;
  final WhatsAppSignupLauncher launcher;
  final WhatsAppOnboardingClient client;
  final WhatsAppRegistrationGuard guard;
  final void Function(WhatsAppOnboardingState) onStateChanged;

  WhatsAppOnboardingState _state;
  WhatsAppSignupAttempt? _attempt;
  WhatsAppSignupResult? _result;

  WhatsAppOnboardingState get state => _state;

  void _emit(WhatsAppOnboardingState next) {
    _state = next;
    onStateChanged(_state);
  }

  /// Abre o diálogo e valida o retorno.
  ///
  /// Todo caminho de falha termina em [WhatsAppOnboardingPhase.failed] com um
  /// motivo — nunca em sucesso silencioso.
  Future<void> start() async {
    if (_state.isBusy) return;
    _result = null;
    _emit(
      const WhatsAppOnboardingState(
        phase: WhatsAppOnboardingPhase.awaitingReturn,
      ),
    );

    final WhatsAppSignupAttempt attempt;
    try {
      // B3: o bind acontece ANTES de montar a URL, porque a porta efêmera
      // precisa entrar no `state` para a página estática de retorno saber
      // para onde devolver o `session_info`.
      final port = await launcher.prepare();
      attempt = flow.begin(loopbackPort: port);
    } on WhatsAppSignupLaunchError {
      _fail(WhatsAppSignupFailure.launchFailed);
      return;
    } on StateError {
      _emit(
        _state.copyWith(
          phase: WhatsAppOnboardingPhase.failed,
          failure: WhatsAppSignupFailure.invalidState,
        ),
      );
      return;
    }
    _attempt = attempt;

    final WhatsAppSignupCallback callback;
    try {
      callback = await launcher.launch(attempt.launchUrl);
    } on WhatsAppSignupTimeout {
      _fail(WhatsAppSignupFailure.invalidState);
      return;
    } on WhatsAppSignupLaunchError {
      _fail(WhatsAppSignupFailure.launchFailed);
      return;
    } catch (_) {
      _fail(WhatsAppSignupFailure.invalidSession);
      return;
    }

    // O usuário cancelou no diálogo da Meta: nada de tratar como sucesso.
    if (callback.wasCancelled) {
      _fail(WhatsAppSignupFailure.missingCode);
      return;
    }

    final result = flow.complete(
      attempt: attempt,
      returnedState: callback.state,
      code: callback.code,
      rawSessionInfo: callback.rawSessionInfo,
    );
    _applyResult(result);
  }

  /// Ingestão do retorno quando ele chega por outro canal (teste, colagem).
  void applyCallback({
    required String returnedState,
    required String? code,
    required String rawSessionInfo,
  }) {
    final attempt = _attempt;
    if (attempt == null) {
      _fail(WhatsAppSignupFailure.invalidState);
      return;
    }
    _applyResult(
      flow.complete(
        attempt: attempt,
        returnedState: returnedState,
        code: code,
        rawSessionInfo: rawSessionInfo,
      ),
    );
  }

  void _applyResult(WhatsAppSignupResult result) {
    _result = result;
    if (!result.isReadyToOnboard) {
      _fail(result.failure ?? WhatsAppSignupFailure.invalidSession);
      return;
    }
    _emit(
      _state.copyWith(
        phase: WhatsAppOnboardingPhase.readyToSubmit,
        sessionInfo: result.sessionInfo,
        clearFailure: true,
        registrationRejection: guard.rejectionReason(
          typedConfirmation: '',
          phoneNumberId: result.sessionInfo?.phoneNumberId,
        ),
      ),
    );
  }

  void _fail(WhatsAppSignupFailure failure) {
    _emit(
      _state.copyWith(phase: WhatsAppOnboardingPhase.failed, failure: failure),
    );
  }

  /// Pede o **plano** à Edge Function: sem `confirm`, nada é executado.
  Future<void> requestPlan({required String pin}) async {
    final result = _result;
    if (result == null || !result.isReadyToOnboard) return;
    _emit(_state.copyWith(phase: WhatsAppOnboardingPhase.submitting));

    final response = await client.onboard(
      code: result.code!,
      wabaId: result.sessionInfo!.wabaId,
      phoneNumberId: result.sessionInfo!.phoneNumberId,
      pin: pin,
    );
    _emit(
      _state.copyWith(
        phase: response.ok
            ? WhatsAppOnboardingPhase.planReady
            : WhatsAppOnboardingPhase.failed,
        plan: response.steps,
        failure: response.ok ? null : WhatsAppSignupFailure.invalidSession,
      ),
    );
  }

  /// Atualiza a trava de registro quando o operador digita a confirmação.
  void updateConfirmation(String typed) {
    final phoneNumberId = _state.sessionInfo?.phoneNumberId;
    final rejection = guard.rejectionReason(
      typedConfirmation: typed,
      phoneNumberId: phoneNumberId,
    );
    _emit(
      _state.copyWith(
        registrationRejection: rejection,
        // `null` significa liberado: precisa ser explícito, senão o motivo
        // anterior ficaria grudado e o botão nunca voltaria a habilitar.
        clearRegistrationRejection: rejection == null,
      ),
    );
  }

  /// Registro real: só executa com as três travas satisfeitas.
  ///
  /// Retorna `false` sem chamar nada quando qualquer trava falhar — é a
  /// proteção contra registro acidental.
  Future<bool> registerRealtime({
    required String typedConfirmation,
    required String pin,
    String? phoneNumberId,
  }) async {
    final result = _result;
    final targetId = phoneNumberId ?? _state.sessionInfo?.phoneNumberId;
    if (result == null || !result.isReadyToOnboard) return false;
    if (!guard.canRegister(
      typedConfirmation: typedConfirmation,
      phoneNumberId: targetId,
    )) {
      _emit(
        _state.copyWith(
          registrationRejection: guard.rejectionReason(
            typedConfirmation: typedConfirmation,
            phoneNumberId: targetId,
          ),
        ),
      );
      return false;
    }

    _emit(
      _state.copyWith(
        isRegistering: true,
        phase: WhatsAppOnboardingPhase.submitting,
      ),
    );
    final response = await client.onboard(
      code: result.code!,
      wabaId: result.sessionInfo!.wabaId,
      phoneNumberId: targetId!,
      pin: pin,
      confirm: 'REGISTER',
    );
    _emit(
      _state.copyWith(
        isRegistering: false,
        phase: response.ok
            ? WhatsAppOnboardingPhase.planReady
            : WhatsAppOnboardingPhase.failed,
        plan: response.steps,
        failure: response.ok ? null : WhatsAppSignupFailure.invalidSession,
      ),
    );
    return response.ok;
  }

  /// Volta ao início sem tocar em nada.
  Future<void> reset() async {
    _attempt = null;
    _result = null;
    await launcher.dispose();
    _emit(const WhatsAppOnboardingState());
  }
}
