import 'dart:async';

/// D1 — Controlador do timer de sincronização automática do WhatsApp.
///
/// Dart puro e sem dependência de Flutter/UI: o objetivo é ser testável de
/// forma determinística (via `fake_async`), sem espera real de relógio.
///
/// Este controlador **apenas agenda** os ciclos e protege contra
/// sobreposição. Nenhuma lógica de negócio vive aqui — quem decide o que
/// fazer a cada ciclo é o `onTick` injetado.
class WhatsAppAutoSync {
  WhatsAppAutoSync({
    required this.onTick,
    this.onError,
    this.interval = defaultInterval,
  });

  /// Intervalo padrão entre sincronizações automáticas.
  ///
  /// 30 segundos: expectativa de resposta rápida no WhatsApp com custo
  /// irrisório (um `GET` pequeno por ciclo).
  static const Duration defaultInterval = Duration(seconds: 30);

  /// Ação executada a cada ciclo. Erros são roteados para [onError].
  final Future<void> Function() onTick;

  /// Recebe erros lançados por [onTick].
  ///
  /// Sem este tratamento o erro viraria uma exceção não capturada na zona
  /// (o callback do `Timer` não tem quem o aguarde). Opcional: se omitido,
  /// o erro é absorvido silenciosamente para não derrubar o timer.
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// Intervalo entre ciclos.
  final Duration interval;

  Timer? _timer;
  bool _isTicking = false;

  /// `true` enquanto o timer estiver agendado.
  bool get isRunning => _timer != null;

  /// `true` enquanto um ciclo estiver em execução.
  bool get isTicking => _isTicking;

  /// Liga o timer.
  ///
  /// Idempotente: chamadas repetidas não criam timers paralelos.
  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(interval, (_) => unawaited(_handleTick()));
  }

  /// Desliga o timer.
  ///
  /// Idempotente. Um ciclo já em execução **não** é interrompido; apenas
  /// novos ciclos deixam de ser agendados.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Desliga e libera o timer.
  void dispose() => stop();

  Future<void> _handleTick() async {
    // Guarda de reentrância: se o ciclo anterior ainda não terminou, este
    // tick é descartado. Evita trabalho concorrente sobre o mesmo inbox
    // quando um ciclo demora mais que o intervalo.
    if (_isTicking) return;
    _isTicking = true;
    try {
      await onTick();
    } catch (error, stackTrace) {
      onError?.call(error, stackTrace);
    } finally {
      _isTicking = false;
    }
  }
}
