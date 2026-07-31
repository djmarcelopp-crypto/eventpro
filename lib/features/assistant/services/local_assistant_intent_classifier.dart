import '../domain/assistant_intent_classifier.dart';
import '../domain/play_quote_summary/play_quote_summary.dart';
import '../models/assistant_confidence.dart';
import '../models/assistant_entity_type.dart';
import '../models/assistant_intent.dart';
import '../models/assistant_intent_type.dart';
import '../models/assistant_parse_result.dart';
import '../models/assistant_request.dart';
import '../utils/assistant_text_normalizer.dart';

/// Deterministic intent classifier with documented precedence.
///
/// Precedence:
/// 0. Explicit quote creation (criar/gerar/novo orçamento) → createQuote path
///    (creation beats read even when an ORC token is present)
/// 1. Unit quote summary/lookup by public number (or ORC- attempt) → readQuote
/// 2. Explicit query verbs (agenda / disponibilidade / procurar / alterar)
/// 3. Explicit creation verbs (criar evento / agendar)
/// 4. Quote commercial cues (orçamento / cotação / valor)
/// 5. Event description without verbs → createQuote (commercial draft) with
///    createEvent as alternative suggestion
/// 6. unknown
class LocalAssistantIntentClassifier implements AssistantIntentClassifier {
  @override
  List<AssistantIntent> classify({
    required AssistantRequest request,
    required AssistantParseResult parseResult,
  }) {
    final folded = AssistantTextNormalizer.fold(request.rawText);
    final intents = <AssistantIntent>[];

    void add(
      AssistantIntentType type,
      double score, {
      required List<String> evidences,
      List<String> reasons = const [],
    }) {
      intents.add(
        AssistantIntent(
          type: type,
          confidence: AssistantConfidence.fromScore(
            score,
            evidences: evidences,
            reasons: reasons,
          ),
          evidences: evidences,
        ),
      );
    }

    final explicitQuoteCreate = _isExplicitQuoteCreation(folded);
    if (!explicitQuoteCreate) {
      final publicNumber = resolveQuotePublicNumber(request.rawText);
      if (publicNumber != null) {
        add(
          AssistantIntentType.readQuote,
          0.95,
          evidences: const ['consulta de orçamento por número público'],
        );
        intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
        return List.unmodifiable(intents);
      }
      final rejectedOrAmbiguous =
          hasRejectedOrAmbiguousQuotePublicNumber(request.rawText);
      if ((rejectedOrAmbiguous || _hasOrcPrefixToken(request.rawText)) &&
          !_isAggregateQuoteListing(folded) &&
          (_isUnitQuoteReadCue(folded) ||
              _mentionsQuote(folded) ||
              rejectedOrAmbiguous)) {
        add(
          AssistantIntentType.readQuote,
          0.92,
          evidences: const ['consulta de orçamento com número inválido/parcial'],
        );
        intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
        return List.unmodifiable(intents);
      }
    }

    if (_hasAny(folded, const [
      'disponivel',
      'disponibilidade',
      'tem equipamento',
      'ha equipamento',
      'há equipamento',
    ])) {
      add(
        AssistantIntentType.checkAvailability,
        0.9,
        evidences: const ['consulta de disponibilidade'],
      );
    }

    if (_hasAny(folded, const [
      'agenda',
      'como esta minha agenda',
      'como está minha agenda',
      'tenho compromisso',
      'estou livre',
    ])) {
      add(
        AssistantIntentType.checkSchedule,
        0.88,
        evidences: const ['consulta de agenda'],
      );
    }

    if (_hasAny(folded, const [
      'procure o cliente',
      'procurar cliente',
      'busque o cliente',
      'buscar cliente',
      'encontre o cliente',
    ])) {
      add(
        AssistantIntentType.searchClient,
        0.9,
        evidences: const ['busca de cliente'],
      );
    }

    if (_hasAny(folded, const [
      'altere',
      'alterar',
      'mude',
      'mudar',
      'atualize',
      'atualizar',
    ]) &&
        _hasAny(folded, const ['evento', 'horario', 'horário', 'data'])) {
      add(
        AssistantIntentType.updateEvent,
        0.85,
        evidences: const ['alteração de evento'],
      );
    }

    final explicitEvent = _hasAny(folded, const [
      'criar evento',
      'agendar evento',
      'marque um evento',
      'marcar evento',
    ]);
    final quoteCue = _hasAny(folded, const [
      'orcamento',
      'orçamento',
      'cotacao',
      'cotação',
      'valor',
      'proposta comercial',
    ]);

    if (explicitEvent) {
      add(
        AssistantIntentType.createEvent,
        0.86,
        evidences: const ['verbo explícito de criação de evento'],
      );
    }
    if (quoteCue || explicitQuoteCreate) {
      add(
        AssistantIntentType.createQuote,
        0.87,
        evidences: const ['termo comercial de orçamento/cotação'],
      );
    }

    final hasEventSignal = parseResult.entities.any(
      (e) =>
          e.type == AssistantEntityType.eventType ||
          e.type == AssistantEntityType.guestCount ||
          e.type == AssistantEntityType.equipment ||
          e.type == AssistantEntityType.service,
    );

    if (!explicitEvent && !quoteCue && !explicitQuoteCreate && hasEventSignal) {
      add(
        AssistantIntentType.createQuote,
        0.62,
        evidences: const ['descrição de evento/serviço sem verbo explícito'],
        reasons: const [
          'Intenção implícita: rascunho comercial (createQuote)',
        ],
      );
      add(
        AssistantIntentType.createEvent,
        0.48,
        evidences: const ['alternativa: possível criação de evento'],
        reasons: const ['Sugestão alternativa sem certeza absoluta'],
      );
    }

    if (intents.isEmpty) {
      add(
        AssistantIntentType.unknown,
        0.2,
        evidences: const ['nenhuma intenção reconhecida'],
      );
    }

    intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
    return List.unmodifiable(intents);
  }

  /// Explicit creation beats unit read even when an ORC token is present.
  static bool _isExplicitQuoteCreation(String folded) {
    return _hasAny(folded, const [
      'criar orcamento',
      'gerar orcamento',
      'novo orcamento',
      'criar um orcamento',
      'gerar um orcamento',
      'criar o orcamento',
      'gerar o orcamento',
      'criar cotacao',
      'gerar cotacao',
      'nova cotacao',
      'nova proposta comercial',
      'criar proposta comercial',
    ]);
  }

  static bool _mentionsQuote(String folded) =>
      folded.contains('orcamento') || folded.contains('cotacao');

  static bool _isUnitQuoteReadCue(String folded) {
    return _hasAny(folded, const [
      'resumo',
      'status',
      'mostre',
      'mostrar',
      'exiba',
      'exibir',
      'consulte',
      'consultar',
      'detalhe',
      'detalhes',
      'veja',
      'ver o orcamento',
      'ver orcamento',
      'abrir orcamento',
      'abre o orcamento',
    ]);
  }

  /// Aggregate listing without a public number must not become readQuote.
  static bool _isAggregateQuoteListing(String folded) {
    if (!_mentionsQuote(folded)) return false;
    return _hasAny(folded, const [
      'listar',
      'liste',
      'ultimos',
      'ultimo',
      'recentes',
      'quantos',
      'quantidade',
      'todos os orcamentos',
      'todos orcamentos',
    ]);
  }

  /// Detects an `ORC-` token attempt without requiring a canonical number.
  static bool _hasOrcPrefixToken(String raw) {
    final upper = raw.toUpperCase();
    var start = 0;
    while (true) {
      final idx = upper.indexOf('ORC-', start);
      if (idx < 0) return false;
      if (idx == 0 || !_isAsciiAlnum(upper.codeUnitAt(idx - 1))) {
        return true;
      }
      start = idx + 4;
    }
  }

  static bool _isAsciiAlnum(int code) {
    final isDigit = code >= 48 && code <= 57;
    final isUpper = code >= 65 && code <= 90;
    final isLower = code >= 97 && code <= 122;
    return isDigit || isUpper || isLower;
  }

  static bool _hasAny(String folded, List<String> needles) {
    for (final needle in needles) {
      if (folded.contains(AssistantTextNormalizer.fold(needle))) return true;
    }
    return false;
  }
}
