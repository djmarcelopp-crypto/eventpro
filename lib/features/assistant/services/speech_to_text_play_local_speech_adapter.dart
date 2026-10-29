import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../domain/play_local_speech/play_local_speech.dart';

/// Adapter de fala do DJ PRO AI para **iPhone e Android**, sobre o plugin
/// `speech_to_text` que já é dependência do projeto (PLAY 024).
///
/// Não é uma segunda infraestrutura: implementa o MESMO contrato
/// [PlayLocalSpeechPort] consumido pela tela do PLAY e pelo composer, então o
/// botão de microfone, o waveform, a permissão, a inserção do texto no campo e
/// o "enviar durante a captura" continuam sendo os já existentes.
///
/// O reconhecimento é o do próprio sistema (Speech framework no iOS,
/// SpeechRecognizer no Android). Nenhum áudio é gravado nem enviado para
/// serviço de terceiros: o texto reconhecido é a única saída.
///
/// Estados/mensagens usam [PlayLocalSpeechLimits]; nada é inventado aqui.
final class SpeechToTextPlayLocalSpeechAdapter implements PlayLocalSpeechPort {
  SpeechToTextPlayLocalSpeechAdapter({SpeechToText? engine})
    : _engine = engine ?? SpeechToText();

  final SpeechToText _engine;
  final _events = StreamController<PlayLocalSpeechEvent>.broadcast();

  /// Sessão viva (uma por vez, como no adapter de macOS).
  String? _activeSessionId;

  /// Terminal já emitido para a sessão atual — nunca duplica.
  bool _terminalSeen = false;

  /// Último texto reconhecido (parcial ou final) da sessão.
  String _lastWords = '';
  bool _initialized = false;

  /// Rede de segurança do `finish`: se o sistema não mandar o final, o texto
  /// já reconhecido é entregue em vez de a captura ficar pendurada.
  Timer? _finishTimer;

  /// `pt_BR` é o formato de locale do plugin (o contrato guarda `pt-BR`).
  static const String _localeId = 'pt_BR';

  @override
  bool get isPlatformSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
  }

  @override
  Stream<PlayLocalSpeechEvent> get events => _events.stream;

  @override
  Future<PlayLocalSpeechProbeResult> probe() async {
    // Sonda NÃO pede TCC: só declara o que é estático na plataforma. O
    // reconhecedor só é inicializado no `start`, quando o usuário toca o
    // microfone.
    return PlayLocalSpeechProbeResult(
      supported: isPlatformSupported,
      localeId: PlayLocalSpeechLimits.localeId,
      recognizerAvailable: isPlatformSupported,
      supportsOnDeviceRecognition: false,
      speechAuth: 'unknown',
      micAuth: 'unknown',
    );
  }

  @override
  Future<void> start({required String sessionId}) async {
    if (!isPlatformSupported) {
      throw const PlayLocalSpeechUnsupportedPlatformException(
        PlayLocalSpeechLimits.unsupportedPlatformPt,
      );
    }
    if (_activeSessionId != null) {
      throw const PlayLocalSpeechBusyException(PlayLocalSpeechLimits.busyPt);
    }

    _activeSessionId = sessionId;
    _terminalSeen = false;
    _lastWords = '';
    _finishTimer?.cancel();

    try {
      if (!_initialized) {
        final ok = await _engine.initialize(
          onError: _onEngineError,
          onStatus: _onEngineStatus,
          finalTimeout: PlayLocalSpeechLimits.finishWait,
        );
        if (!ok) {
          throw const PlayLocalSpeechPermissionDeniedException(
            PlayLocalSpeechLimits.permissionDeniedPt,
          );
        }
        _initialized = true;
      }

      await _engine.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          localeId: _localeId,
          partialResults: true,
          // `false` = o sistema escolhe: usa o reconhecedor local quando o
          // idioma está baixado e cai para o do sistema quando não está. Com
          // `true` a captura falharia em aparelhos sem o pacote de pt-BR.
          onDevice: false,
          listenMode: ListenMode.dictation,
          // Exatamente os limites do contrato (60 s de captura / 8 s de
          // silêncio), para o comportamento não divergir do macOS.
          listenFor: PlayLocalSpeechLimits.maxListen,
          pauseFor: PlayLocalSpeechLimits.initialSilence,
          autoPunctuation: true,
        ),
      );
    } on PlayLocalSpeechException {
      _activeSessionId = null;
      rethrow;
    } catch (_) {
      _activeSessionId = null;
      throw const PlayLocalSpeechEngineException(
        PlayLocalSpeechLimits.engineFailedPt,
      );
    }

    _emit(sessionId, PlayLocalSpeechEventType.started);
  }

  @override
  Future<void> finish({required String sessionId}) async {
    if (_activeSessionId != sessionId) return;
    _finishTimer?.cancel();
    try {
      await _engine.stop();
    } catch (_) {
      // Idempotente: o timer abaixo garante o terminal.
    }
    // O sistema normalmente manda o resultado final ao parar. Se não mandar,
    // entrega o que já foi reconhecido (o contrato garante texto ou "sem
    // fala", nunca uma captura pendurada).
    _finishTimer = Timer(PlayLocalSpeechLimits.finishWait, () {
      if (_activeSessionId != sessionId || _terminalSeen) return;
      _emitFinal(sessionId);
    });
  }

  @override
  Future<void> cancel({required String sessionId}) async {
    if (_activeSessionId != null && _activeSessionId != sessionId) return;
    _finishTimer?.cancel();
    try {
      await _engine.cancel();
    } catch (_) {
      // Idempotente.
    }
    if (!_terminalSeen) {
      _emit(sessionId, PlayLocalSpeechEventType.cancelled);
    }
    _activeSessionId = null;
    _terminalSeen = true;
  }

  @override
  Future<void> disposeSession() async {
    _finishTimer?.cancel();
    try {
      await _engine.cancel();
    } catch (_) {
      // ignore
    }
    _activeSessionId = null;
    _terminalSeen = true;
    _lastWords = '';
  }

  // ── Eventos do plugin ──────────────────────────────────────────────────────

  void _onResult(SpeechRecognitionResult result) {
    final sessionId = _activeSessionId;
    if (sessionId == null || _terminalSeen) return;

    final words = result.recognizedWords.trim();
    if (words.isNotEmpty) _lastWords = words;

    if (result.finalResult) {
      _emitFinal(sessionId, words: words);
      return;
    }
    if (words.isEmpty) return;
    _emit(
      sessionId,
      PlayLocalSpeechEventType.partial,
      text: words,
    );
  }

  void _onEngineStatus(String status) {
    final sessionId = _activeSessionId;
    if (sessionId == null || _terminalSeen) return;
    if (status == 'done' || status == 'notListening') {
      _finishTimer?.cancel();
      _emitFinal(sessionId);
    }
  }

  void _onEngineError(SpeechRecognitionError error) {
    final sessionId = _activeSessionId;
    if (sessionId == null || _terminalSeen) return;
    _finishTimer?.cancel();
    final msg = error.errorMsg;
    if (msg == 'error_no_match' || msg == 'error_speech_timeout') {
      _emit(sessionId, PlayLocalSpeechEventType.noSpeech);
      _activeSessionId = null;
      _terminalSeen = true;
      return;
    }
    if (msg == 'error_permission') {
      _emit(
        sessionId,
        PlayLocalSpeechEventType.failed,
        code: 'permissionDenied',
        message: PlayLocalSpeechLimits.permissionDeniedPt,
      );
      _activeSessionId = null;
      _terminalSeen = true;
      return;
    }
    _emit(
      sessionId,
      PlayLocalSpeechEventType.failed,
      code: error.permanent ? 'engineFailed' : 'transientFailed',
      message: PlayLocalSpeechLimits.genericFailedPt,
    );
    if (error.permanent) {
      _activeSessionId = null;
      _terminalSeen = true;
    }
  }

  // ── Emissão ────────────────────────────────────────────────────────────────

  void _emitFinal(String sessionId, {String? words}) {
    if (_terminalSeen) return;
    final text = (words ?? _lastWords).trim();
    if (text.isEmpty) {
      _emit(sessionId, PlayLocalSpeechEventType.noSpeech);
    } else {
      _emit(sessionId, PlayLocalSpeechEventType.finalResult, text: text);
    }
    _activeSessionId = null;
    _terminalSeen = true;
  }

  void _emit(
    String sessionId,
    PlayLocalSpeechEventType type, {
    String? text,
    String? code,
    String? message,
  }) {
    if (_events.isClosed) return;
    _events.add(
      PlayLocalSpeechEvent(
        sessionId: sessionId,
        type: type,
        text: text,
        code: code,
        message: message,
      ),
    );
  }
}
