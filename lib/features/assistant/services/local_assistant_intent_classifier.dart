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
        intents.sort(
          (a, b) => b.confidence.score.compareTo(a.confidence.score),
        );
        return List.unmodifiable(intents);
      }
      final rejectedOrAmbiguous = hasRejectedOrAmbiguousQuotePublicNumber(
        request.rawText,
      );
      if ((rejectedOrAmbiguous || _hasOrcPrefixToken(request.rawText)) &&
          !_isAggregateQuoteListing(folded) &&
          (_isUnitQuoteReadCue(folded) ||
              _mentionsQuote(folded) ||
              rejectedOrAmbiguous)) {
        add(
          AssistantIntentType.readQuote,
          0.92,
          evidences: const [
            'consulta de orçamento com número inválido/parcial',
          ],
        );
        intents.sort(
          (a, b) => b.confidence.score.compareTo(a.confidence.score),
        );
        return List.unmodifiable(intents);
      }
    }

    // C5.9 — aggregate quote reads (list/status) without a public number go
    // through the structured read pipeline instead of the create path.
    final quoteReadCue =
        _mentionsQuote(folded) &&
        !explicitQuoteCreate &&
        _hasAny(folded, const [
          'pendente',
          'aguardando',
          'aprovacao',
          'aprovado',
          'aprovados',
          'enviado',
          'enviados',
          'ultimo',
          'ultimos',
          'vencido',
          'vencidos',
          'status',
          'quantos',
          'quantidade',
          'listar',
          'liste',
          'lista',
          'recentes',
          'aberto',
          'abertos',
          'em andamento',
        ]);
    if (quoteReadCue) {
      add(
        AssistantIntentType.quoteStatusRead,
        0.9,
        evidences: const ['consulta de lista/status de orçamentos'],
      );
      intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
      return List.unmodifiable(intents);
    }

    // CP-4 — Contratos READ vs WRITE. A request to create, edit, approve,
    // cancel or sign a contract must never become a read here. It also has no
    // write intent to fall back on (CP-4 ships no contract mutation), so such a
    // turn simply stays conversational.
    if (_isContractRead(folded)) {
      add(
        AssistantIntentType.contractRead,
        0.9,
        evidences: const ['consulta de contrato'],
      );
      intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
      return List.unmodifiable(intents);
    }

    // C5.11 — equipment READ vs WRITE. Write requests ("coloca o QSC em
    // manutenção") and commercial drafting phrases ("festa com equipamentos
    // de som") must never become reads. Reads are only recognized from
    // explicit inventory/status cues.
    if (_isEquipmentRead(folded)) {
      add(
        AssistantIntentType.equipmentRead,
        0.9,
        evidences: const ['consulta de equipamento/estoque'],
      );
      intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
      return List.unmodifiable(intents);
    }

    // CP-5 — Operações (lotes) READ vs WRITE. "Criar o lote", "avançar para
    // preparação", "registrar a saída" must never become reads, and because no
    // lot write intent exists, such a turn stays conversational.
    if (_isOperationalLotRead(folded)) {
      add(
        AssistantIntentType.operationalLotRead,
        0.9,
        evidences: const ['consulta de operações'],
      );
      intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
      return List.unmodifiable(intents);
    }

    // CP-5 — Logística (frota) READ vs WRITE. "Cadastrar um veículo", "colocar
    // em manutenção" must never become reads.
    if (_isVehicleRead(folded)) {
      add(
        AssistantIntentType.vehicleRead,
        0.9,
        evidences: const ['consulta de logística'],
      );
      intents.sort((a, b) => b.confidence.score.compareTo(a.confidence.score));
      return List.unmodifiable(intents);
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
        reasons: const ['Intenção implícita: rascunho comercial (createQuote)'],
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

  /// CP-4 — deterministic contract read detection. READ-ONLY by construction:
  /// write/destructive wording never becomes a read, and because this codebase
  /// has no contract write intent, such a turn stays conversational rather than
  /// mutating anything.
  static bool _isContractRead(String folded) {
    if (!_mentionsContract(folded)) return false;
    if (_isExplicitContractWrite(folded)) return false;
    return _hasContractReadCue(folded);
  }

  static bool _mentionsContract(String folded) =>
      _hasAny(folded, const ['contrato', 'contratos', 'ctr-']);

  /// Question/status vocabulary that marks a contract **read**.
  static bool _hasContractReadCue(String folded) => _hasAny(folded, const [
    'como esta',
    'como estao',
    'qual',
    'quais',
    'quantos',
    'quantas',
    'status',
    'situacao',
    'resumo',
    'detalhe',
    'detalhes',
    'me mostra',
    'mostrar',
    'listar',
    'liste',
    'meus contratos',
    'todos os contratos',
    'tem contrato',
    'existe contrato',
    'esta assinado',
    'estao assinados',
    'foi assinado',
    'assinado',
    'vigencia',
    'vence',
    'vencimento',
    'expira',
    'quando',
  ]);

  /// Create/approve/cancel/edit wording. Deliberately excludes the substring
  /// `assina`, which also occurs inside the read word `assinado` — signing is
  /// covered by `assinar` instead, which shares no prefix with it.
  static bool _isExplicitContractWrite(String folded) => _hasAny(folded, const [
    'criar',
    'cria ',
    'crie',
    'gerar',
    'gera ',
    'gere',
    'geracao de contrato',
    'emitir',
    'emite',
    'aprovar',
    'aprova ',
    'aprove',
    'cancelar',
    'cancela ',
    'cancele',
    'editar',
    'edita ',
    'edite',
    'alterar',
    'altera ',
    'altere',
    'excluir',
    'exclui',
    'deletar',
    'deleta',
    'assinar',
    'novo contrato',
    'fazer o contrato',
    'faz o contrato',
  ]);

  /// CP-5 — deterministic operational-lot read detection. READ-ONLY by
  /// construction: write/execution wording ("criar o lote", "avançar para
  /// preparação", "registrar a saída") never becomes a read, and because this
  /// codebase has no lot write intent, such a turn stays conversational rather
  /// than mutating anything.
  static bool _isOperationalLotRead(String folded) {
    if (!_mentionsOperationalLot(folded)) return false;
    if (_isExplicitOperationalLotWrite(folded)) return false;
    return _hasOperationalLotReadCue(folded);
  }

  static bool _mentionsOperationalLot(String folded) =>
      _hasAny(folded, const ['lote', 'lotes', 'operacao', 'lot-']);

  /// Question/status vocabulary that marks an operational-lot **read**.
  static bool _hasOperationalLotReadCue(String folded) => _hasAny(folded, const [
    'como esta',
    'como estao',
    'qual',
    'quais',
    'quantos',
    'quantas',
    'status',
    'situacao',
    'resumo',
    'detalhe',
    'detalhes',
    'me mostra',
    'mostrar',
    'listar',
    'liste',
    'meus lotes',
    'todos os lotes',
    'tem lote',
    'existe lote',
    'em preparacao',
    'em retorno',
    'conferencia',
    'planejado',
    'planejados',
    'pronto',
    'prontos',
    'finalizado',
    'finalizados',
    'cancelado',
    'cancelados',
  ]);

  /// Lot execution/destructive wording. Deliberately avoids substrings that
  /// also occur inside the read cues above: `finaliza`/`encerra`/`cancela` are
  /// listed with a trailing space (or in an inflected form that is not a
  /// prefix of `finalizado`/`cancelado`) so a read like "lotes finalizados"
  /// never matches the write guard.
  static bool _isExplicitOperationalLotWrite(String folded) =>
      _hasAny(folded, const [
        'criar',
        'cria ',
        'crie',
        'gerar',
        'gera ',
        'gere',
        'novo lote',
        'fazer um lote',
        'faz um lote',
        'montar o lote',
        'monta o lote',
        'cancelar',
        'cancela ',
        'cancele',
        'editar',
        'edita ',
        'edite',
        'alterar',
        'altera ',
        'altere',
        'excluir',
        'exclui',
        'deletar',
        'deleta',
        'avancar',
        'avanca ',
        'avance',
        'colocar',
        'coloca ',
        'coloque',
        'registrar',
        'registra ',
        'registre',
        'finalizar',
        'finaliza ',
        'finalize',
        'encerrar',
        'encerra ',
        'encerre',
        'mover para',
        'concluir checklist',
        'marcar o checklist',
      ]);

  /// CP-5 — deterministic fleet read detection. READ-ONLY by construction: a
  /// request to register a vehicle or change its status never becomes a read,
  /// and no vehicle write intent exists to fall back on.
  ///
  /// `transporte`/`frete`/`logistica` are weak anchors — a person says them
  /// about an event's transport, not about the fleet. They only count when no
  /// agenda/client/event distractor is present. `veiculo`/`frota`/`caminhao` and
  /// a plate in the `ABC-1234` shape are strong enough on their own.
  static bool _isVehicleRead(String folded) {
    final strong =
        _hasAny(folded, const ['veiculo', 'frota', 'caminhao']) ||
        _hasPlateToken(folded);
    final weak = _hasAny(folded, const ['transporte', 'frete', 'logistica']);
    if (!strong && !weak) return false;
    if (_isExplicitVehicleWrite(folded)) return false;
    if (!_hasVehicleReadCue(folded)) return false;
    if (!strong && _hasDomainDistractor(folded)) return false;
    return true;
  }

  /// A plate-shaped token (`ABC-1234` / `ABC1234`) is fleet evidence only when
  /// the phrase actually says "placa": public numbers like `CTR-2026-0001` and
  /// `LOT-2026-0001` share the same shape and belong to other modules. The bare
  /// word "placa" is not an anchor either — in this ERP it also names an audio
  /// panel ("placa de som").
  static bool _hasPlateToken(String folded) =>
      folded.contains('placa') &&
      RegExp(r'\b[a-z]{3}-?\d{4}\b').hasMatch(folded);

  /// Question/status vocabulary that marks a fleet **read**.
  static bool _hasVehicleReadCue(String folded) => _hasAny(folded, const [
    'como esta',
    'como estao',
    'qual',
    'quais',
    'quantos',
    'quantas',
    'status',
    'situacao',
    'resumo',
    'detalhe',
    'detalhes',
    'me mostra',
    'mostrar',
    'listar',
    'liste',
    'minha frota',
    'meus veiculos',
    'todos os veiculos',
    'tem veiculo',
    'existe veiculo',
    'esta disponivel',
    'estao disponiveis',
    'esta em manutencao',
    'estao em manutencao',
    'esta indisponivel',
    'estao indisponiveis',
    'disponivel',
    'disponiveis',
    'manutencao',
    'indisponivel',
    'indisponiveis',
    'inativo',
    'inativos',
    'capacidade',
  ]);

  /// Fleet execution/destructive wording.
  static bool _isExplicitVehicleWrite(String folded) {
    if (_hasAny(folded, const [
      'cadastrar',
      'cadastra ',
      'cadastre',
      'criar',
      'cria ',
      'crie',
      'novo veiculo',
      'adicionar veiculo',
      'adiciona um veiculo',
      'editar',
      'edita ',
      'edite',
      'alterar',
      'altera ',
      'altere',
      'excluir',
      'exclui',
      'deletar',
      'deleta',
      'colocar em manutencao',
      'coloca em manutencao',
      'coloque em manutencao',
      'mudar o status',
      'muda o status',
      'mude o status',
      'atribuir',
      'atribui ',
      'vincular',
      'vincula ',
      'vincule',
      'designar',
      'designa ',
    ])) {
      return true;
    }
    // "colocar o caminhão em manutenção" — the mutating verb and the target
    // state may be separated by the vehicle itself, so a plain phrase list is
    // not enough. A bare status question ("quais veículos estão em manutenção?")
    // carries none of these verbs and stays a read.
    if (folded.contains('manutencao') &&
        _hasAny(folded, const [
          'colocar',
          'coloca ',
          'coloque',
          'colocando',
          'manda',
          'mande',
          'mandar',
          'deixa',
          'deixe',
          'deixar',
          'poe',
          'retira',
          'retirar',
          'tira',
          'tirar',
          'libera',
          'liberar',
        ])) {
      return true;
    }
    return false;
  }

  /// C5.11 — deterministic equipment read detection. Write requests and
  /// commercial drafting phrases never become reads.
  static bool _isEquipmentRead(String folded) {
    if (isExplicitEquipmentWrite(folded)) return false;
    if (_mentionsEquipment(folded)) {
      return _hasEquipmentReadCue(folded);
    }
    // Specific item without the word "equipamento": "O QSC está disponível?".
    if (_hasAny(folded, const [
      'esta disponivel',
      'estao disponiveis',
      'esta em manutencao',
      'estao em manutencao',
      'esta indisponivel',
      'estao indisponiveis',
      'esta livre',
      'estao livres',
      'esta alugado',
      'estao alugados',
      'esta reservado',
      'esta em uso',
      'esta parado',
      'esta parada',
    ])) {
      if (_hasDomainDistractor(folded)) return false;
      // "Quais veículos estão disponíveis?" is a fleet read, not a stock read:
      // the bare availability cue belongs to the inventory only when the phrase
      // does not name the fleet.
      if (_mentionsVehicleDomain(folded)) return false;
      return true;
    }
    return false;
  }

  /// Unambiguous fleet vocabulary — anchors that never describe an inventory
  /// item the way "placa" (audio panel) or "transporte" (event logistics) can.
  static bool _mentionsVehicleDomain(String folded) => _hasAny(folded, const [
    'veiculo',
    'veiculos',
    'frota',
    'caminhao',
    'caminhoes',
    'carreta',
    'carretas',
    'onibus',
  ]);

  static bool _hasEquipmentReadCue(String folded) => _hasAny(folded, const [
    'tem equipamento',
    'tem algum equipamento',
    'ha equipamento',
    'algum equipamento',
    'quais equipamentos',
    'quantos equipamentos',
    'equipamentos estao',
    'equipamento esta',
    'equipamentos em',
    'equipamento em',
    'em manutencao',
    'manutencao',
    'disponivel',
    'disponiveis',
    'indisponivel',
    'indisponiveis',
    'alugado',
    'alugados',
    'reservado',
    'inativo',
    'inativos',
    'em estoque',
    'status do equipamento',
    'status dos equipamentos',
    'livre',
    'livres',
    'parado',
    'parados',
    'em uso',
    'quantidade de equipamentos',
    'quantos estao',
  ]);

  static bool _mentionsEquipment(String folded) =>
      _hasAny(folded, const ['equipamento', 'equipamentos', 'estoque']);

  /// Agenda/client/event/temporal distractors — a bare availability cue like
  /// "O hotel está disponível?" must not be forced into the inventory module.
  static bool _hasDomainDistractor(String folded) => _hasAny(folded, const [
    'agenda',
    'compromisso',
    'reuniao',
    'horario',
    'cliente',
    'evento',
    'amanha',
    'hoje',
    'esta semana',
    'essa semana',
    'proxima semana',
    'semana que vem',
    'estou',
    'voce esta',
    'você está',
  ]);

  /// C5.11 — explicit equipment/stock WRITE requests ("coloca o QSC em
  /// manutenção", "marca esse equipamento como indisponível"). The PLAY never
  /// executes them in this checkpoint; the pipeline replies that the action is
  /// not available. Aggregate questions ("quais equipamentos estão em
  /// manutenção?") are reads even when a colloquial verb appears.
  static bool isExplicitEquipmentWrite(String folded) {
    if (_hasAny(folded, const [
      'quais',
      'quantos',
      'quantas',
      'que equipamentos',
      'tem algum equipamento',
      'ha algum equipamento',
      'algum equipamento',
    ])) {
      return false;
    }
    if (!_mentionsEquipment(folded) &&
        !folded.contains('manutencao') &&
        !folded.contains('indisponivel') &&
        !folded.contains('reservado')) {
      return false;
    }
    return _hasAny(folded, const [
      'coloca',
      'colocar',
      'coloque',
      'marca',
      'marcar',
      'marque',
      'registra',
      'registrar',
      'registre',
      'baixa',
      'baixar',
      'baixe',
      'movimenta',
      'movimentar',
      'reserva',
      'reservar',
      'reserve',
      'libera',
      'liberar',
      'cadastra',
      'cadastrar',
      'remove',
      'remover',
      'desativa',
      'desativar',
      'altera',
      'alterar',
      'atualiza',
      'atualizar',
    ]);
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
