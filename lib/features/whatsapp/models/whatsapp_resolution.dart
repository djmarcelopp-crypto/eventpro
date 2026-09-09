import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/quotes/models/quote.dart';

/// D1 — resultado determinístico da identificação
/// telefone → cliente → evento → orçamento.
///
/// O resolvedor nunca inventa informação: se não houver correspondência
/// segura, o [kind] reflete exatamente o que se sabe.
enum WhatsAppClientResolutionKind {
  /// O telefone não corresponde a nenhum cliente cadastrado.
  unknownContact,

  /// Cliente identificado, mas sem orçamento/evento correspondente.
  identifiedNoQuote,

  /// Cliente identificado com exatamente um orçamento.
  singleQuote,

  /// Mais de um orçamento possível — é preciso pedir esclarecimento.
  ambiguous,
}

class WhatsAppClientResolution {
  const WhatsAppClientResolution({
    required this.kind,
    this.client,
    this.quotes = const [],
  });

  final WhatsAppClientResolutionKind kind;

  /// Cliente identificado (null para [WhatsAppClientResolutionKind.unknownContact]).
  final Client? client;

  /// Orçamentos do cliente, ordenados do mais recente para o mais antigo.
  /// Vazio quando não há orçamentos identificados.
  final List<Quote> quotes;
}
