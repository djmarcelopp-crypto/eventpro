import '../../../../core/formatting/brazilian_date_format.dart';
import 'play_date_resolution_kind.dart';

/// Deterministic date resolution for one PLAY turn.
///
/// Pure value — never persists and never mutates the ERP.
class PlayDateResolution {
  const PlayDateResolution({
    required this.kind,
    this.dateFrom,
    this.dateTo,
    this.label,
    this.originalPhrase,
    this.issues = const [],
  });

  factory PlayDateResolution.none({String? originalPhrase}) {
    return PlayDateResolution(
      kind: PlayDateResolutionKind.none,
      originalPhrase: originalPhrase,
    );
  }

  factory PlayDateResolution.single(
    DateTime date, {
    String? originalPhrase,
    List<String> issues = const [],
  }) {
    return PlayDateResolution(
      kind: PlayDateResolutionKind.single,
      dateFrom: date,
      dateTo: date,
      label: BrazilianDateFormat.format(date),
      originalPhrase: originalPhrase,
      issues: issues,
    );
  }

  factory PlayDateResolution.window({
    required DateTime from,
    required DateTime to,
    String? label,
    String? originalPhrase,
    List<String> issues = const [],
  }) {
    return PlayDateResolution(
      kind: PlayDateResolutionKind.window,
      dateFrom: from,
      dateTo: to,
      label:
          label ??
          '${BrazilianDateFormat.format(from)} a ${BrazilianDateFormat.format(to)}',
      originalPhrase: originalPhrase,
      issues: issues,
    );
  }

  /// C5.9 — window starting at [from] with no end bound (e.g. "próximo
  /// evento"). Downstream adapters treat a null [dateTo] as unbounded.
  factory PlayDateResolution.openWindow(
    DateTime from, {
    String? label,
    String? originalPhrase,
    List<String> issues = const [],
  }) {
    return PlayDateResolution(
      kind: PlayDateResolutionKind.window,
      dateFrom: from,
      dateTo: null,
      label: label ?? BrazilianDateFormat.format(from),
      originalPhrase: originalPhrase,
      issues: issues,
    );
  }

  final PlayDateResolutionKind kind;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String? label;
  final String? originalPhrase;
  final List<String> issues;

  bool get resolved => kind != PlayDateResolutionKind.none;

  /// Fields consumed by downstream modules / query planner (C2+).
  Map<String, Object?> toFields() {
    if (!resolved) return const {};
    return {
      'dateFrom': ?_isoValue(dateFrom),
      'dateTo': ?_isoValue(dateTo),
      'dateLabel': ?label,
    };
  }

  static String? _isoValue(DateTime? date) => date == null ? null : _iso(date);

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'dateFrom': dateFrom == null ? null : _iso(dateFrom!),
    'dateTo': dateTo == null ? null : _iso(dateTo!),
    'label': label,
    'originalPhrase': originalPhrase,
    'issues': issues,
    'resolved': resolved,
    'persists': false,
    'altersErp': false,
    'executesActions': false,
  };

  static String _iso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
