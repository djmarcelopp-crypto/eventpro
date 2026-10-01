import '../../../../core/formatting/brazilian_date_format.dart';
import 'play_revenue_forecast_projection.dart';
import 'play_revenue_forecast_result.dart';

/// Deterministic PT-BR phrasing of a revenue-forecast result.
///
/// CP-6 — every sentence is built from real facts the adapter resolved. Nothing
/// is paraphrased by a model: the number, the count and the period come straight
/// from the projection, and a partial total is always labelled as partial.
abstract final class PlayRevenueForecastPhraser {
  /// How many contract numbers the answer lists before summarising the rest.
  static const int maxListedContracts = 3;

  static String phrase(PlayRevenueForecastResult result) {
    return switch (result) {
      PlayRevenueForecastFound(:final projection) => _found(projection),
      PlayRevenueForecastEmpty(:final periodFrom, :final periodTo) => _empty(
        periodFrom,
        periodTo,
      ),
      PlayRevenueForecastMissingPeriod() => _missingPeriod(),
      PlayRevenueForecastInvalidPeriod() => _invalidPeriod(),
      PlayRevenueForecastCapabilityDisabled() => _capabilityDisabled(),
      PlayRevenueForecastInternalFallback() => _internalFallback(),
    };
  }

  static String _found(PlayRevenueForecastProjection projection) {
    final window = _window(projection.periodFrom, projection.periodTo);
    final total = formatBrl(projection.totalCents);
    final count = projection.signedContractCount;
    final plural = count == 1 ? '' : 's';

    final buffer = StringBuffer()
      ..write('Faturamento previsto $window: $total')
      ..write(' — $count contrato$plural assinado$plural com evento no período');
    final named = _named(projection);
    if (named != null) {
      buffer.write('. Contratos: $named');
    }
    buffer.write('.');

    final caveats = _caveats(projection);
    for (final caveat in caveats) {
      buffer.write(' $caveat');
    }
    return buffer.toString();
  }

  static String _empty(DateTime from, DateTime to) {
    final window = _window(from, to);
    return 'Nenhum contrato assinado com evento $window. '
        'O faturamento previsto desse período é R\$ 0,00.';
  }

  static String _missingPeriod() {
    return 'O faturamento previsto é a soma dos contratos assinados por data do '
        'evento. Me diz o período — por exemplo, "no mês que vem" ou '
        '"em novembro" — que eu somo para você.';
  }

  static String _invalidPeriod() {
    return 'Esse período ficou invertido, então não consigo somar com '
        'segurança. Me diz de novo — por exemplo, "de novembro a dezembro".';
  }

  static String _capabilityDisabled() {
    return 'Não consigo consultar seus contratos neste momento.';
  }

  static String _internalFallback() {
    return 'Não consegui consultar os contratos agora. Tenta de novo em '
        'instantes?';
  }

  /// At most [maxListedContracts] public numbers, then "e mais N".
  static String? _named(PlayRevenueForecastProjection projection) {
    final numbers = projection.contracts
        .map((contract) => contract.publicNumber)
        .whereType<String>()
        .toList(growable: false);
    if (numbers.isEmpty) return null;
    final shown = numbers.take(maxListedContracts).toList(growable: false);
    final hidden = numbers.length - shown.length;
    final tail = hidden > 0 ? ' e mais $hidden' : '';
    return '${shown.join(', ')}$tail';
  }

  /// Honesty about a total that is not exact. Never dressed up as a full figure.
  static List<String> _caveats(PlayRevenueForecastProjection projection) {
    final caveats = <String>[];
    if (projection.unpricedContractCount > 0) {
      final count = projection.unpricedContractCount;
      final plural = count == 1 ? '' : 's';
      caveats.add(
        'Ficou fora da soma $count contrato$plural assinado$plural do período '
        'sem valor localizado.',
      );
    }
    if (projection.scanCapped) {
      caveats.add(
        'A lista de contratos atingiu o limite de leitura, então esse valor é '
        'um piso, não o total fechado.',
      );
    }
    return caveats;
  }

  static String _window(DateTime from, DateTime to) {
    final start = BrazilianDateFormat.format(from);
    final end = BrazilianDateFormat.format(to);
    if (_sameDay(from, to)) return 'em $start';
    return 'de $start a $end';
  }

  /// `R$ 1.234,56` — pure and deterministic, so the assistant feature keeps its
  /// distance from the ERP modules (it imports no other feature).
  static String formatBrl(int cents) {
    final negative = cents < 0;
    final absolute = negative ? -cents : cents;
    final reais = absolute ~/ 100;
    final centavos = (absolute % 100).toString().padLeft(2, '0');
    final digits = reais.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '${negative ? '-' : ''}R\$ $buffer,$centavos';
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
