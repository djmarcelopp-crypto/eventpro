import '../../utils/assistant_text_normalizer.dart';
import '../play_date_resolution/play_date_resolution.dart';

/// A recognised "faturamento previsto" question.
class PlayRevenueForecastRequest {
  const PlayRevenueForecastRequest({this.periodFrom, this.periodTo});

  final DateTime? periodFrom;
  final DateTime? periodTo;

  /// `true` when the question carries a period the forecast can be summed over.
  bool get hasPeriod => periodFrom != null && periodTo != null;
}

/// Deterministic detection of a "faturamento previsto" turn.
///
/// CP-6 — the product decision pins the concept to **signed contracts**, so the
/// resolver only fires on wording that unambiguously asks for a *forecast*:
/// `quanto vou faturar…`, `faturamento previsto`, `previsão de faturamento`,
/// `receita prevista`.
///
/// It deliberately does **not** fire on invoicing wording (`nota fiscal`,
/// `fatura`, `NF`, `faturei`, `faturamento do mês`) nor on financial wording
/// (`a receber`, `fluxo de caixa`). Those keep whatever the assistant already
/// answered before: the invoicing and financial modules stay out of scope in
/// this cycle, and reading "faturamento do mês" as the forecast would be
/// inventing a definition the Product Owner did not give.
///
/// The period is never invented: when [PlayDateResolution] could not pin one,
/// the request comes back without a period and the assistant asks for it.
class PlayRevenueForecastResolver {
  const PlayRevenueForecastResolver();

  /// Wording that always means "forecast", on its own.
  static const List<String> _forecastMarkers = [
    'faturamento previsto',
    'previsao de faturamento',
    'receita prevista',
    'previsao de receita',
  ];

  /// Wording that only means "forecast" together with a future marker, so a
  /// bare "faturar" cannot hijack an invoicing question.
  static const List<String> _forecastNouns = ['faturar', 'faturamento'];

  static const List<String> _futureMarkers = [
    'vou',
    'vamos',
    'irei',
    'vai',
    'previst',
    'previsao',
    'esperad',
    'devo',
    'deveria',
  ];

  /// Wording that unambiguously belongs to invoicing / financial. When present
  /// the resolver stays out of the turn, even if a forecast marker also matched.
  static const List<String> _outOfScopeMarkers = [
    'nota fiscal',
    'notas fiscais',
    'nfs-e',
    'nfse',
    'faturei',
    'faturado',
    'faturada',
    'a receber',
    'recebiveis',
    'fluxo de caixa',
    'conta a pagar',
    'conta a receber',
    'cobranca',
  ];

  /// The standalone token "nf" — matched on its own so "nfse" and ordinary
  /// words containing the letters are not caught twice.
  static final RegExp _nfToken = RegExp(r'\bnf\b');

  /// Returns the recognised request, or `null` when the turn is not a
  /// forecast question at all.
  PlayRevenueForecastRequest? resolve(
    String text, {
    PlayDateResolution? dateResolution,
  }) {
    final folded = AssistantTextNormalizer.fold(text);
    if (folded.trim().isEmpty) return null;
    if (!_isForecastQuestion(folded)) return null;

    final from = dateResolution?.dateFrom;
    final to = dateResolution?.dateTo ?? from;
    if (from == null || to == null) {
      return const PlayRevenueForecastRequest();
    }
    return PlayRevenueForecastRequest(periodFrom: from, periodTo: to);
  }

  static bool _isForecastQuestion(String folded) {
    if (_nfToken.hasMatch(folded)) return false;
    for (final marker in _outOfScopeMarkers) {
      if (folded.contains(marker)) return false;
    }
    for (final marker in _forecastMarkers) {
      if (folded.contains(marker)) return true;
    }
    // "quanto vou faturar…" — the quantity word is what separates a forecast
    // question from "vamos faturar isso depois", which is not a question about a
    // period at all.
    if (!folded.contains('quanto')) return false;
    final mentionsForecast = _forecastNouns.any(folded.contains);
    if (!mentionsForecast) return false;
    return _futureMarkers.any(folded.contains);
  }
}
