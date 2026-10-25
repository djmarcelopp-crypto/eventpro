import 'agent_tool_result.dart';

/// FASE 4E — anchors what the user reads after a **verified write** to the record
/// that was really persisted.
///
/// A verified write returns the record read back from the same persistence. The
/// reasoner is instructed to phrase the outcome from that result, but a model can
/// still recall a value that came from nowhere: in homologation the assistant
/// asserted "ORC-2026-0015" while the persisted quotes were 0009/0013/0014.
/// Nothing compared the two, so the divergence reached the user.
///
/// This closes that gap without trusting the model, and it does so **per entity**
/// — an agenda event is not a quote and must never be described as one.
abstract final class VerifiedWriteReconciliation {
  /// `ORC-2026-0014`, `CTR-2026-0003`, `NF-2026-0007` — the public numbers the
  /// UI shows. Public prefixes are uppercase and at least two letters long.
  static final RegExp _publicNumber = RegExp(r'\b([A-Z]{2,5})-\d{4}-\d{3,6}\b');

  /// The identity of the record this turn really wrote, or null when the turn is
  /// not a verified write carrying an identity of its own.
  static VerifiedWriteIdentity? identityOf(AgentToolResult result) {
    if (!result.ok || !result.verified) return null;
    final data = result.data;
    if (data is! Map) return null;

    // Entity with a public number (quotes, contracts, invoices): the number the
    // module wrote back is the one the UI shows.
    final record = data['record'];
    if (record is Map) {
      final number = _text(record['quoteNumber']) ?? _text(record['number']);
      if (number != null) {
        return VerifiedWriteIdentity.publicNumber(number);
      }
    }

    // Entity identified by its own data (agenda events have no public number).
    // Inventing a `quoteNumber` for an event would be a lie, so the anchor is the
    // record as it was read back, plus the deterministic sentence the module built.
    final verified = data['verified'];
    if (verified is Map) {
      final title = _text(verified['title']);
      if (title != null) {
        return VerifiedWriteIdentity.eventRecord(
          title: title,
          summary: _text(data['summary']),
        );
      }
    }

    return null;
  }

  /// The public number the write really produced, or null. Kept for callers that
  /// only care about number-bearing entities.
  static String? verifiedNumber(AgentToolResult result) =>
      identityOf(result)?.publicNumber;

  /// The fact handed to the reasoner so it never has to recall one.
  static String anchorInstruction(VerifiedWriteIdentity identity) =>
      identity.anchorInstruction;

  /// Enforces the verified identity on the final text.
  ///
  /// [evidence] is everything this turn's tool results actually produced. It is
  /// what makes "unbacked citation" checkable: a number that appears in no tool
  /// result of the turn was not produced by the ERP.
  static VerifiedWriteText reconcile({
    required String text,
    required AgentToolResult result,
    String evidence = '',
  }) {
    final identity = identityOf(result);
    if (identity == null || text.isEmpty) {
      return VerifiedWriteText(text: text);
    }

    if (identity.kind == VerifiedWriteIdentityKind.publicNumber) {
      return _reconcilePublicNumber(text: text, number: identity.publicNumber!);
    }
    return _inspectEventRecord(text: text, evidence: evidence);
  }

  /// The entity has one public number. A citation of the *same kind* that is not
  /// it is a divergence and is corrected to the number the read-back confirmed.
  ///
  /// Numbers of another kind (a contract, an invoice) and text without citations
  /// are returned untouched: the prefix must match, so a different record type is
  /// never rewritten.
  static VerifiedWriteText _reconcilePublicNumber({
    required String text,
    required String number,
  }) {
    final prefix = _prefixOf(number);
    final divergences = <String>{};
    final corrected = text.replaceAllMapped(_publicNumber, (match) {
      final cited = match.group(0)!;
      if (cited == number) return cited;
      if (prefix != null && match.group(1) != prefix) return cited;
      divergences.add(cited);
      return number;
    });

    return VerifiedWriteText(
      text: corrected,
      authoritativeNumber: number,
      divergences: divergences.toList(growable: false)..sort(),
    );
  }

  /// The entity has no public number of its own (an agenda event). There is no
  /// number to correct to, so the text is **never rewritten** — mangling a
  /// legitimate mention of a real record would be worse than the risk it removes.
  /// What is checked is that the reply does not present a record number that no
  /// tool result of this turn produced, and the fact is reported for audit.
  static VerifiedWriteText _inspectEventRecord({
    required String text,
    required String evidence,
  }) {
    final unbacked = <String>{};
    for (final match in _publicNumber.allMatches(text)) {
      final cited = match.group(0)!;
      if (!evidence.contains(cited)) unbacked.add(cited);
    }
    return VerifiedWriteText(
      text: text,
      unbackedNumbers: unbacked.toList(growable: false)..sort(),
    );
  }

  static String? _prefixOf(String number) {
    final dash = number.indexOf('-');
    return dash <= 0 ? null : number.substring(0, dash);
  }

  static String? _text(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

/// What a verified write can be anchored on. The kind decides the guarantee: a
/// public number can be corrected, an event can only be described.
enum VerifiedWriteIdentityKind {
  /// The record has a public number the UI shows (quote, contract, invoice).
  publicNumber,

  /// The record is identified by its own data (an agenda event).
  eventRecord,
}

/// The identity of a written record, typed so each entity keeps its own rules.
class VerifiedWriteIdentity {
  const VerifiedWriteIdentity._({
    required this.kind,
    this.publicNumber,
    this.title,
    this.summary,
  });

  factory VerifiedWriteIdentity.publicNumber(String number) =>
      VerifiedWriteIdentity._(
        kind: VerifiedWriteIdentityKind.publicNumber,
        publicNumber: number,
      );

  factory VerifiedWriteIdentity.eventRecord({
    required String title,
    String? summary,
  }) => VerifiedWriteIdentity._(
    kind: VerifiedWriteIdentityKind.eventRecord,
    title: title,
    summary: summary,
  );

  final VerifiedWriteIdentityKind kind;

  /// e.g. `ORC-2026-0014`. Present on [VerifiedWriteIdentityKind.publicNumber].
  final String? publicNumber;

  /// The record title read back. Present on [VerifiedWriteIdentityKind.eventRecord].
  final String? title;

  /// The deterministic sentence the module built from the read-back, when any.
  final String? summary;

  /// The fact handed to the reasoner. Exposes the verified identity and, for an
  /// entity without a public number, forbids attributing one to it.
  String get anchorInstruction => switch (kind) {
    VerifiedWriteIdentityKind.publicNumber =>
      'RESULTADO VERIFICADO: o registro gravado é $publicNumber. Ao relatar '
          'a conclusão, cite exatamente esse número. É proibido citar qualquer '
          'outro número de orçamento: se um número for necessário, use '
          '$publicNumber.',
    VerifiedWriteIdentityKind.eventRecord =>
      'RESULTADO VERIFICADO: o compromisso gravado na agenda é "$title"'
          '${summary == null ? '' : ' — $summary'}. Descreva exatamente esse '
          'compromisso, com esses dados. Este é um evento de agenda: ele NÃO '
          'tem número de orçamento, contrato ou fatura — é proibido atribuir '
          'qualquer um desses números a ele.',
  };

  String get diagnosticTag => switch (kind) {
    VerifiedWriteIdentityKind.publicNumber => 'publicNumber:$publicNumber',
    VerifiedWriteIdentityKind.eventRecord => 'eventRecord:$title',
  };
}

/// Outcome of [VerifiedWriteReconciliation.reconcile].
class VerifiedWriteText {
  const VerifiedWriteText({
    required this.text,
    this.authoritativeNumber,
    this.divergences = const [],
    this.unbackedNumbers = const [],
  });

  /// The text to show — corrected when [corrected].
  final String text;

  /// The number the write really produced, when the turn had one.
  final String? authoritativeNumber;

  /// Numbers cited that the write never produced, corrected in [text].
  final List<String> divergences;

  /// Numbers cited that no tool result of this turn produced. Never rewritten:
  /// reported so an unbacked citation is auditable.
  final List<String> unbackedNumbers;

  bool get corrected => divergences.isNotEmpty;

  /// Boundary facts for homologation evidence — never a decision input.
  List<String> get diagnostics => [
    if (corrected)
      'replyNumberDivergence:${divergences.join('|')}->$authoritativeNumber',
    if (unbackedNumbers.isNotEmpty)
      'replyUnbackedRecordNumber:${unbackedNumbers.join('|')}',
  ];

  /// The single diagnostic, kept for callers that only expect one.
  String? get diagnostic => diagnostics.isEmpty ? null : diagnostics.first;
}
