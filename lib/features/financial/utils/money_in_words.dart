/// Valor monetário por extenso em português (pt-BR).
///
/// Usado no recibo: reais e centavos, com as concordâncias corretas
/// (`um real`, `dois reais`, `um centavo`, `dois centavos`) e as regras de
/// ligação do português (`mil e duzentos`, `dois milhões quinhentos mil`).
///
/// A função recebe CENTAVOS, exatamente o que está persistido no lançamento —
/// nenhum arredondamento é introduzido aqui.
abstract class MoneyInWords {
  static const _units = [
    '',
    'um',
    'dois',
    'três',
    'quatro',
    'cinco',
    'seis',
    'sete',
    'oito',
    'nove',
  ];

  static const _teens = [
    'dez',
    'onze',
    'doze',
    'treze',
    'quatorze',
    'quinze',
    'dezesseis',
    'dezessete',
    'dezoito',
    'dezenove',
  ];

  static const _tens = [
    '',
    '',
    'vinte',
    'trinta',
    'quarenta',
    'cinquenta',
    'sessenta',
    'setenta',
    'oitenta',
    'noventa',
  ];

  static const _hundreds = [
    '',
    'cento',
    'duzentos',
    'trezentos',
    'quatrocentos',
    'quinhentos',
    'seiscentos',
    'setecentos',
    'oitocentos',
    'novecentos',
  ];

  /// `12345` → `cento e vinte e três reais e quarenta e cinco centavos`.
  static String fromCents(int cents) {
    if (cents == 0) {
      return 'zero reais';
    }

    final negative = cents < 0;
    final absolute = cents.abs();
    final reais = absolute ~/ 100;
    final centavos = absolute % 100;

    final parts = <String>[];
    if (reais > 0) {
      final words = integerToWords(reais);
      final needsDe = words.endsWith('milhão') || words.endsWith('milhões');
      parts.add(
        needsDe ? '$words de reais' : '$words ${reais == 1 ? 'real' : 'reais'}',
      );
    }
    if (centavos > 0) {
      parts.add(
        '${integerToWords(centavos)} '
        '${centavos == 1 ? 'centavo' : 'centavos'}',
      );
    }

    final words = parts.join(' e ');
    return negative ? 'menos $words' : words;
  }

  /// Inteiro positivo por extenso (0 a 999.999.999).
  static String integerToWords(int value) {
    if (value == 0) {
      return 'zero';
    }
    if (value < 0) {
      return 'menos ${integerToWords(value.abs())}';
    }
    if (value < 1000) {
      return _belowThousand(value);
    }
    if (value < 1000000) {
      final thousands = value ~/ 1000;
      final rest = value % 1000;
      final prefix = thousands == 1
          ? 'mil'
          : '${_belowThousand(thousands)} mil';
      if (rest == 0) {
        return prefix;
      }
      return _joinGroups(prefix, rest);
    }

    final millions = value ~/ 1000000;
    final rest = value % 1000000;
    final prefix = millions == 1
        ? 'um milhão'
        : '${integerToWords(millions)} milhões';
    if (rest == 0) {
      return prefix;
    }
    return _joinGroups(prefix, rest);
  }

  /// Liga dois grupos numéricos com a conjunção "e" nos casos previstos pela
  /// norma do português: resto menor que cem ou centena redonda.
  ///
  /// `1.200` → `mil e duzentos`; `1.234` → `mil duzentos e trinta e quatro`;
  /// `2.500.000` → `dois milhões e quinhentos mil`.
  static String _joinGroups(String prefix, int rest) {
    final needsConjunction = rest < 100 || rest % 100 == 0;
    return needsConjunction
        ? '$prefix e ${integerToWords(rest)}'
        : '$prefix ${integerToWords(rest)}';
  }

  static String _belowThousand(int value) {
    if (value == 100) {
      return 'cem';
    }

    final hundreds = value ~/ 100;
    final rest = value % 100;

    final parts = <String>[];
    if (hundreds > 0) {
      parts.add(_hundreds[hundreds]);
    }
    if (rest > 0) {
      parts.add(_belowHundred(rest));
    }
    return parts.join(' e ');
  }

  static String _belowHundred(int value) {
    if (value < 10) {
      return _units[value];
    }
    if (value < 20) {
      return _teens[value - 10];
    }
    final tens = value ~/ 10;
    final units = value % 10;
    return units == 0 ? _tens[tens] : '${_tens[tens]} e ${_units[units]}';
  }
}
