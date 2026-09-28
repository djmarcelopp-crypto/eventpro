import '../../utils/assistant_text_normalizer.dart';

/// CP-P3 — lightweight, deterministic field extraction for a turn.
///
/// Verbatim move of `PlayLocalPipeline._extractFields` together with its
/// private helpers (`_extractEquipmentSearch`, `_isEquipmentSearchPrefix`,
/// `_isEquipmentArticle`, `_hasAggregateEquipmentCue`, `_contextStopwords`).
/// Same heuristics, same order, same contract: never an ERP write and never an
/// invented missing value.
///
/// The C5.11 equipment search term and the aggregate-question guard move
/// together because they are only reachable from here.
class PlayFieldExtractor {
  const PlayFieldExtractor();

  static const Set<String> _contextStopwords = {
    'o',
    'a',
    'os',
    'as',
    'um',
    'uma',
    'do',
    'da',
    'dos',
    'das',
    'de',
    'no',
    'na',
    'nos',
    'nas',
    'em',
    'para',
    'com',
    'sem',
    'por',
    'sobre',
    'entre',
    'e',
    'ou',
    'se',
  };

  Map<String, Object?> extract(String text) {
    // Lightweight heuristics — never ERP writes; never invent missing values.
    final fields = <String, Object?>{};
    final lower = text.toLowerCase();

    String? labeled(String key) {
      final re = RegExp('$key\\s*[:=]\\s*([^;\\n]+)', caseSensitive: false);
      final m = re.firstMatch(text);
      if (m == null) return null;
      final v = m.group(1)?.trim();
      if (v == null || v.isEmpty) return null;
      return v;
    }

    void put(String field, List<String> labels) {
      for (final l in labels) {
        final v = labeled(l);
        if (v != null) {
          fields[field] = v;
          return;
        }
      }
    }

    put('client', const ['cliente', 'client']);
    put('event', const ['evento', 'event']);
    put('venue', const ['local', 'venue']);
    put('date', const ['data', 'date']);
    put('time', const ['horario', 'horário', 'time']);
    put('power', const ['energia', 'potencia', 'potência', 'power']);
    put('setup', const ['montagem', 'setup']);
    put('equipment', const ['equipamentos', 'equipment']);
    put('team', const ['equipe', 'team']);
    put('audience', const ['convidados', 'publico', 'público', 'audience']);
    put('owner', const ['responsavel', 'responsável', 'owner']);
    put('structure', const ['estrutura', 'structure', 'palco']);
    put('phase', const ['fase', 'phase', 'stage']);

    // C5.11 — specific equipment search term ("o qsc 12.2 está disponível?").
    final equipmentSearch = _extractEquipmentSearch(lower);
    if (equipmentSearch != null) {
      fields['equipmentSearch'] = equipmentSearch;
    }

    if (lower.contains('eventos hoje:') || lower.contains('eventoshoje:')) {
      final part = text.split(
        RegExp(r'eventos\s*hoje:\s*', caseSensitive: false),
      );
      if (part.length > 1) {
        final names = part[1]
            .split(RegExp(r'[;\n]'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty && !s.contains(':'))
            .take(8)
            .toList();
        if (names.isNotEmpty) fields['eventsToday'] = names;
      }
    }
    if (lower.contains('energia pendente') ||
        lower.contains('energiapendente')) {
      fields['energiaPendente'] = true;
    }
    if (lower.contains('sem equipe') || lower.contains('equipe pendente')) {
      fields['equipePendente'] = true;
    }
    if (lower.contains('risco crítico') || lower.contains('risco critico')) {
      fields['critical'] = true;
      fields['riscoCritico'] = true;
    }
    if (lower.contains('cronograma apertado')) {
      fields['cronogramaApertado'] = true;
    }
    if (lower.contains('cliente aguardando')) {
      fields['clienteAguardando'] = true;
    }

    if (lower.contains('cliente') && fields['client'] == null) {
      final parts = text.split(RegExp(r'cliente\s+', caseSensitive: false));
      if (parts.length > 1) {
        final first = parts[1].split(RegExp(r'[\s,.]')).first.trim();
        if (!_contextStopwords.contains(first.toLowerCase())) {
          fields['client'] = first;
        }
      }
    }
    if (lower.contains('evento') && fields['event'] == null) {
      fields['eventType'] = 'evento';
    }
    if (lower.contains('vip')) fields['eventType'] = 'vip';
    if (lower.contains('corporativo')) fields['eventType'] = 'corporativo';
    if (lower.contains('led')) fields['notes'] = 'led';
    if (lower.contains('gerador')) {
      fields['notes'] = '${fields['notes'] ?? ''} gerador'.trim();
    }

    if (lower.contains('local pendente') || lower.contains('sem local')) {
      fields['localPendente'] = true;
    }
    if (lower.contains('equipe incompleta')) {
      fields['equipeIncompleta'] = true;
    }
    if (lower.contains('documentação ausente') ||
        lower.contains('documentacao ausente')) {
      fields['documentacaoAusente'] = true;
    }
    if (lower.contains('local confirmado')) {
      fields['localConfirmado'] = true;
    }
    if (lower.contains('energia confirmada')) {
      fields['energiaConfirmada'] = true;
    }
    if (lower.contains('equipe confirmada') ||
        lower.contains('equipe completa')) {
      fields['equipeConfirmada'] = true;
    }
    if (lower.contains('equipamento confirmado') ||
        lower.contains('equipamentos ok') ||
        lower.contains('equipamentos prontos')) {
      fields['equipamentoConfirmado'] = true;
    }
    if (lower.contains('cronograma ok') ||
        lower.contains('cronograma confirmado')) {
      fields['cronogramaOk'] = true;
    }
    if (lower.contains('cliente ok') || lower.contains('cliente alinhado')) {
      fields['clienteOk'] = true;
    }
    if (lower.contains('documentação ok') ||
        lower.contains('documentacao ok') ||
        lower.contains('contrato assinado')) {
      fields['documentacaoOk'] = true;
    }
    if (lower.contains('logística ok') || lower.contains('logistica ok')) {
      fields['logisticaOk'] = true;
    }
    if (lower.contains('comunicação ok') ||
        lower.contains('comunicacao ok') ||
        lower.contains('briefing ok')) {
      fields['comunicacaoOk'] = true;
    }

    if (lower.contains('lifecycle ready') ||
        lower.contains('lifecycle diz ready')) {
      fields['lifecycleReady'] = true;
    }
    if (lower.contains('preparation blocked') ||
        lower.contains('preparation diz blocked')) {
      fields['preparationBlocked'] = true;
    }
    if (lower.contains('proposta pronta') ||
        lower.contains('pronto para proposta')) {
      fields['proposalReady'] = true;
    }
    if (lower.contains('contrato inexistente') ||
        lower.contains('sem contrato')) {
      fields['contratoInexistente'] = true;
    }
    if (lower.contains('agenda marca reunião') ||
        lower.contains('agenda marca reuniao') ||
        lower.contains('reunião na agenda')) {
      fields['agendaReuniao'] = true;
    }
    if (lower.contains('pronto para montagem')) {
      fields['prontoMontagem'] = true;
    }
    if (lower.contains('eventos ativos:')) {
      final part = text.split(
        RegExp(r'eventos ativos:\s*', caseSensitive: false),
      );
      if (part.length > 1) {
        final n = int.tryParse(part[1].trim().split(RegExp(r'\s|;')).first);
        if (n != null) fields['activeEvents'] = n;
      }
    }

    return fields;
  }

  /// C5.11 — extracts a specific equipment search term before a status cue:
  /// "o qsc 12.2 está disponível?" → "qsc 12.2". Aggregate questions
  /// ("quais/tem algum/quantos equipamentos...") never match. The term is the
  /// allowlisted search the C3 planner forwards as a `name contains` filter.
  /// Accents are folded so "disponível"/"manutenção" match the status cues.
  static String? _extractEquipmentSearch(String lower) {
    final folded = AssistantTextNormalizer.fold(lower);
    if (_hasAggregateEquipmentCue(folded)) return null;
    final cue = RegExp(
      r'(est[aá]|est[aã]o|estiver|fica|ficam|encontra-se|encontram-se)\s+'
      r'(disponive(?:l|is)|em manutencao|indisponive(?:l|is)|livres?'
      r'|alugados?|reservados?|em uso|parados?|paradas?|inativos?|em estoque)\b',
    ).firstMatch(folded);
    if (cue == null) return null;
    final before = folded.substring(0, cue.start).trim();
    final tokens = before
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final item = <String>[];
    for (final token in tokens.reversed) {
      if (item.length >= 4) break;
      item.insert(0, token);
    }
    while (item.isNotEmpty && _isEquipmentSearchPrefix(item.first)) {
      item.removeAt(0);
    }
    if (item.isNotEmpty) {
      final last = item.length - 1;
      item[last] = item[last].replaceAll(RegExp(r'[?!.,;:]+$'), '');
    }
    if (item.isEmpty) return null;
    if (item.length == 1 && _isEquipmentArticle(item.first)) return null;
    return item.join(' ');
  }

  static bool _isEquipmentSearchPrefix(String token) =>
      _contextStopwords.contains(token) ||
      const {
        'tem',
        'ha',
        'há',
        'qual',
        'qualquer',
        'sabe',
        'saber',
        'se',
        'voce',
        'você',
        'me',
        'diga',
      }.contains(token);

  static bool _isEquipmentArticle(String token) => const {
    'o',
    'a',
    'os',
    'as',
    'um',
    'uma',
    'este',
    'esta',
    'esse',
    'essa',
    'isso',
    'ele',
    'ela',
  }.contains(token);

  static bool _hasAggregateEquipmentCue(String lower) {
    return lower.contains('quais') ||
        lower.contains('quantos') ||
        lower.contains('quantas') ||
        lower.contains('tem algum') ||
        lower.contains('ha algum') ||
        lower.contains('algum equipamento') ||
        lower.contains('tem equipamento') ||
        lower.contains('ha equipamento') ||
        lower.contains('listar') ||
        lower.contains('lista de equipamentos') ||
        lower.contains('todos os equipamentos');
  }
}
