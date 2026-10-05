import 'dart:convert';

import '../../utils/assistant_text_normalizer.dart';

/// FASE 3 — structural write-intent extraction for the deterministic reasoner.
///
/// This is **inside the brain**: it turns a user turn into the arguments of a
/// write tool, exactly like `AgentAgendaSlotParser` does for the Agenda. It is
/// structural (verb cue + entity noun + extracted values), never a list of
/// example sentences, and it decides nothing about validity — the module write
/// port owns validation, the Write Guard owns confirmation.
///
/// It deliberately has no opinion about *whether* an operation is allowed: it
/// only reports "the user asked for X with these values".
class AgentErpWriteIntent {
  const AgentErpWriteIntent({required this.tool, this.arguments = const {}});

  final String tool;
  final Map<String, Object?> arguments;

  Map<String, Object?> toDeterministicMap() => {
    'tool': tool,
    'argumentKeys': arguments.keys.toList()..sort(),
  };
}

class AgentErpWriteParser {
  const AgentErpWriteParser();

  static const String createClientTool = 'create_client';
  static const String updateClientTool = 'update_client';
  static const String updateEquipmentTool = 'update_equipment';

  /// Verbs that ask to change an existing record.
  static const List<String> _updateCues = [
    'atualiz',
    'alter',
    'mud',
    'corrig',
    'troc',
    'ajust',
    'coloc',
    'deixa',
    'poe',
    'põe',
  ];

  static const List<String> _equipmentNouns = [
    'equipament',
    'estoque',
    'item',
  ];

  /// Full forms used to *extract* the item name. The cue list above holds
  /// stems (for containment checks); a stem cannot be used to anchor a regex
  /// because "equipament" would never be followed by a space inside
  /// "equipamento".
  static const List<String> _equipmentNameAnchors = [
    'equipamento',
    'equipaments',
    'estoque',
    'item',
    'equipment',
  ];

  static const String _clientNoun = 'cliente';

  /// Parses a turn into a write intent, or null when the turn is not a command
  /// for one of the supported operations.
  AgentErpWriteIntent? parse(String text) {
    final raw = text.trim();
    if (raw.isEmpty) return null;
    final folded = AssistantTextNormalizer.fold(raw);

    if (_looksLikeClientCreation(folded)) {
      return AgentErpWriteIntent(
        tool: createClientTool,
        arguments: _clientCreateArguments(raw),
      );
    }

    if (_hasAny(folded, _updateCues)) {
      final mentionsClient = folded.contains(_clientNoun);
      final mentionsContact =
          folded.contains('telefone') ||
          folded.contains('fone') ||
          folded.contains('email') ||
          folded.contains('e-mail') ||
          folded.contains('whats') ||
          folded.contains('zap');
      final target = extractTargetName(raw);
      if (mentionsClient || (mentionsContact && target != null)) {
        return AgentErpWriteIntent(
          tool: updateClientTool,
          arguments: _clientUpdateArguments(raw, folded),
        );
      }

      if (_hasAny(folded, _equipmentNouns)) {
        final status = _statusFromFold(folded);
        final quantity = _extractQuantity(folded, raw);
        if (status != null || quantity != null) {
          return AgentErpWriteIntent(
            tool: updateEquipmentTool,
            arguments: _equipmentUpdateArguments(raw, folded),
          );
        }
      }
    }

    return null;
  }

  /// "criar um cliente" — the verb must take the client noun as its object, so
  /// "cria um evento para o cliente João" is not read as a client creation.
  static bool _looksLikeClientCreation(String folded) => RegExp(
    '(?:cri|cadastr|adicion|inclu|registr)[a-z]*'
    r'\s+(?:um\s+|uma\s+)?(?:novo\s+|nova\s+)?'
    'client',
  ).hasMatch(folded);

  Map<String, Object?> _clientCreateArguments(String raw) {
    final name = extractName(raw);
    return {'name': ?name};
  }

  /// Interprets a bare turn as a name while the conversation is filling the
  /// name slot of an open client creation ("Cria um cliente." → "João da
  /// Silva."). Returns null for anything that is not plausibly just a name.
  static String? extractBareName(String text) {
    final clean = _stripTrailingPunctuation(text).trim();
    if (clean.isEmpty) return null;
    final folded = AssistantTextNormalizer.fold(clean);
    if (folded.length > 60) return null;
    if (_bareNameNoise.contains(folded)) return null;
    // Reject anything that carries a command/verb signal.
    if (_hasAny(folded, const [
      'cri',
      'cadastr',
      'atualiz',
      'alter',
      'mud',
      'corrig',
      'troc',
      'agenda',
      'evento',
      'orcamento',
      'orçamento',
      'equipament',
      'estoque',
      'telefone',
      'email',
      'whats',
    ])) {
      return null;
    }
    final match = RegExp(r"^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ\s']*$").firstMatch(clean);
    if (match == null) return null;
    final name = _cleanName(clean, allowConnectives: true);
    if (name == null) return null;
    final words = name.split(RegExp(r'\s+'));
    if (words.length > 5) return null;
    return name;
  }

  static const Set<String> _bareNameNoise = {
    'sim',
    'nao',
    'não',
    'ok',
    'pode',
    'confirma',
    'confirmo',
    'isso',
    'claro',
    'beleza',
    'tanto',
    'faz',
    'obrigado',
    'obrigada',
    'valeu',
  };

  /// Extracts the free-form name of a client from a creation turn. Structural
  /// markers first (`chamado`, `nome`), then the noun itself.
  static String? extractName(String text) {
    final clean = _stripTrailingPunctuation(text);

    for (final marker in const ['chamado', 'chamada']) {
      final regex = RegExp(
        '$marker\\s+([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ\\s\']*)',
        caseSensitive: false,
      );
      final match = regex.firstMatch(clean);
      final candidate = _cleanName(match?.group(1));
      if (candidate != null) return candidate;
    }

    final nameMarker = RegExp(
      r"nome\s+(?:completo\s+)?(?:d[eo]\s+)?([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ\s']*)",
      caseSensitive: false,
    );
    final nameMatch = nameMarker.firstMatch(clean);
    final nameCandidate = _cleanName(nameMatch?.group(1));
    if (nameCandidate != null) return nameCandidate;

    // Fallback: whatever follows the client noun, minus stopwords.
    final clientMarker = RegExp(
      '$_clientNoun\\s+([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ\\s\']*)',
      caseSensitive: false,
    );
    final clientMatch = clientMarker.firstMatch(clean);
    return _cleanName(clientMatch?.group(1));
  }

  /// Name of the client an update turn refers to (`o telefone do João …`).
  static String? extractTargetName(String text) {
    final clean = _stripTrailingPunctuation(text);
    // Word boundary so a `da`/`do` *inside* a word ("muda", "atualiza") is not
    // mistaken for the preposition that introduces the target name.
    final beforeValue = RegExp(
      '\\b(?:d[oa]|de)\\s+([A-Za-zÀ-ÿ]+(?:\\s+[A-Za-zÀ-ÿ]+)*?)'
      '\\s+(?:para|pra|com|:)',
      caseSensitive: false,
    );
    final match = beforeValue.firstMatch(clean);
    final candidate = _cleanName(match?.group(1));
    if (candidate != null) return candidate;

    // "atualiza o cliente João" — the name after the noun.
    final afterNoun = RegExp(
      '$_clientNoun\\s+(?:chamado\\s+)?([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ\\s\']*)',
      caseSensitive: false,
    );
    final nounMatch = afterNoun.firstMatch(clean);
    return _cleanName(nounMatch?.group(1));
  }

  Map<String, Object?> _clientUpdateArguments(String raw, String folded) {
    final arguments = <String, Object?>{};
    final target = extractTargetName(raw);
    if (target != null) arguments['clientNameContains'] = target;

    final email = _extractEmail(raw);
    final phone = _extractDigits(raw);
    final mentionsWhatsApp = folded.contains('whats') || folded.contains('zap');
    final mentionsPhone = folded.contains('telefone') || folded.contains('fone');
    final mentionsEmail = folded.contains('email') || folded.contains('e-mail');
    final mentionsNotes =
        folded.contains('observa') ||
        folded.contains('nota') ||
        folded.contains('anota');

    if (mentionsEmail && email != null) {
      arguments['email'] = email;
    }
    if (mentionsWhatsApp && phone != null) {
      arguments['whatsApp'] = phone;
    } else if (mentionsPhone && phone != null) {
      arguments['phone'] = phone;
    } else if (email == null && phone != null) {
      // The user gave a number without naming the field: it is the phone.
      arguments['phone'] = phone;
    }
    if (mentionsNotes) {
      // The note text is whatever follows "observação"/"nota".
      final note = _extractAfter(raw, const ['observação', 'observacao', 'nota']);
      if (note != null) arguments['notes'] = note;
    }
    return arguments;
  }

  Map<String, Object?> _equipmentUpdateArguments(String raw, String folded) {
    final arguments = <String, Object?>{};
    final name = extractEquipmentName(raw);
    if (name != null) arguments['equipmentNameContains'] = name;

    final status = _statusFromFold(folded);
    if (status != null) arguments['status'] = status;

    final quantity = _extractQuantity(folded, raw);
    if (quantity != null) arguments['totalQuantity'] = quantity;
    return arguments;
  }

  static String? extractEquipmentName(String text) {
    final clean = _stripTrailingPunctuation(text);
    String? raw;
    for (final anchor in _equipmentNameAnchors) {
      final regex = RegExp(
        '\\b$anchor\\s+([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ0-9\\s\']*)',
        caseSensitive: false,
      );
      raw = regex.firstMatch(clean)?.group(1);
      if (raw != null) break;
    }
    if (raw == null) return null;
    // Drop the trailing actionable clause (" em manutenção", " para 10").
    final trimmed = raw
        .replaceAll(
          RegExp(
            r'\s+(?:em|para|pra|com)\s+.*$',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    return _cleanName(trimmed);
  }

  static String? _statusFromFold(String folded) {
    if (folded.contains('manutenc')) return 'maintenance';
    if (folded.contains('reserv')) return 'reserved';
    if (folded.contains('inativ') || folded.contains('desativ')) {
      return 'inactive';
    }
    if (folded.contains('disponi') || folded.contains('livre')) {
      return 'available';
    }
    return null;
  }

  static int? _extractQuantity(String folded, String raw) {
    final regex = RegExp(
      r'(?:quantidade|qtd|unidades?|estoque)\D{0,12}(\d{1,5})',
      caseSensitive: false,
    );
    final match = regex.firstMatch(folded);
    if (match != null) return int.tryParse(match.group(1)!);
    // "passa Caixa de Som para 10"
    final para = RegExp(
      r'\bpara\s+(\d{1,5})\b',
      caseSensitive: false,
    );
    final paraMatch = para.firstMatch(AssistantTextNormalizer.fold(raw));
    if (paraMatch != null) return int.tryParse(paraMatch.group(1)!);
    return null;
  }

  static String? _extractEmail(String text) {
    final match = RegExp(
      r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
    ).firstMatch(text);
    return match?.group(0);
  }

  static String? _extractDigits(String text) {
    final matches = RegExp(r'\d[\d\s().-]{7,}\d').allMatches(text);
    String? best;
    for (final match in matches) {
      final digits = match.group(0)!.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 10 || digits.length > 13) continue;
      if (best == null || digits.length > best.length) best = digits;
    }
    return best;
  }

  static String? _extractAfter(String text, List<String> markers) {
    final lower = text.toLowerCase();
    for (final marker in markers) {
      final index = lower.indexOf(marker);
      if (index < 0) continue;
      final tail = _stripTrailingPunctuation(
        text.substring(index + marker.length),
      ).replaceFirst(RegExp(r'^\s*:?\s*'), '');
      final clean = _cleanName(tail, allowConnectives: true);
      if (clean != null) return clean;
    }
    return null;
  }

  static String? _cleanName(String? raw, {bool allowConnectives = false}) {
    if (raw == null) return null;
    var candidate = _stripTrailingPunctuation(raw).trim();
    if (candidate.isEmpty) return null;

    // Trim leading stopwords the regex may have captured.
    const leading = [
      'chamado',
      'chamada',
      'novo',
      'nova',
      'de nome',
      'nome',
      'de',
      'do',
      'da',
      'com',
      'como',
    ];
    var changed = true;
    while (changed) {
      changed = false;
      final lower = candidate.toLowerCase();
      for (final stop in leading) {
        if (lower == stop || lower.startsWith('$stop ')) {
          candidate = candidate.substring(stop.length).trim();
          changed = true;
          break;
        }
      }
    }
    if (candidate.isEmpty) return null;

    // Keep only the leading name run: letters, spaces, apostrophes and the
    // connectives "de/da/do/dos/das/e". Anything else ends the name.
    final words = candidate.split(RegExp(r'\s+'));
    final kept = <String>[];
    const connectives = {'de', 'da', 'do', 'dos', 'das', 'e'};
    for (final word in words) {
      final isName = RegExp(r"^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ']*$").hasMatch(word);
      final isConnective = connectives.contains(word.toLowerCase());
      final hasUpper = RegExp(r'[A-ZÀ-Þ]').hasMatch(word);
      if (isName && (hasUpper || isConnective || kept.isNotEmpty)) {
        // A lowercase word that is not a connective only continues a name that
        // already started (article/particle), except at the very beginning.
        if (!hasUpper && !isConnective) break;
        kept.add(word);
      } else {
        break;
      }
    }
    if (kept.isEmpty) return null;
    if (!allowConnectives && kept.length == 1) {
      final only = kept.first.toLowerCase();
      if (connectives.contains(only)) return null;
    }
    return kept.join(' ');
  }

  static String _stripTrailingPunctuation(String text) =>
      text.replaceAll(RegExp(r'[\s.,;:!?]+$'), '').trim();

  static bool _hasAny(String folded, List<String> cues) {
    for (final cue in cues) {
      if (folded.contains(cue)) return true;
    }
    return false;
  }

  /// Deterministic JSON of a parsed intent (debug/tests).
  static String encode(AgentErpWriteIntent intent) => jsonEncode({
    'tool': intent.tool,
    'argumentKeys': intent.arguments.keys.toList()..sort(),
  });
}
