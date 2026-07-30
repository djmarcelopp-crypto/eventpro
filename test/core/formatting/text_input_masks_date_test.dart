import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/core/formatting/text_input_masks.dart';

TextEditingValue _typeChar(
  BrazilianDateInputFormatter formatter,
  TextEditingValue current,
  String appendedRawChar,
) {
  final newText = current.text + appendedRawChar;
  return formatter.formatEditUpdate(
    current,
    TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    ),
  );
}

void main() {
  group('BrazilianDateInputFormatter', () {
    test('insere barras automaticamente conforme o usuário digita', () {
      final formatter = BrazilianDateInputFormatter();
      var value = const TextEditingValue(text: '');

      value = _typeChar(formatter, value, '3');
      expect(value.text, '3');

      value = _typeChar(formatter, value, '0');
      expect(value.text, '30');

      value = _typeChar(formatter, value, '0');
      expect(value.text, '30/0');

      value = _typeChar(formatter, value, '7');
      expect(value.text, '30/07');

      value = _typeChar(formatter, value, '2');
      expect(value.text, '30/07/2');

      value = _typeChar(formatter, value, '0');
      expect(value.text, '30/07/20');

      value = _typeChar(formatter, value, '2');
      expect(value.text, '30/07/202');

      value = _typeChar(formatter, value, '6');
      expect(value.text, '30/07/2026');
    });

    test('colar 8 dígitos de uma vez produz DD/MM/AAAA', () {
      final formatter = BrazilianDateInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '30072026',
          selection: TextSelection.collapsed(offset: 8),
        ),
      );
      expect(result.text, '30/07/2026');
    });

    test('aceita colar texto já formatado, reaplicando a máscara', () {
      final formatter = BrazilianDateInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '30/07/2026',
          selection: TextSelection.collapsed(offset: 10),
        ),
      );
      expect(result.text, '30/07/2026');
    });

    test('limita a 8 dígitos e duas barras mesmo com excesso de entrada', () {
      final formatter = BrazilianDateInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '300720261234',
          selection: TextSelection.collapsed(offset: 12),
        ),
      );
      expect(result.text, '30/07/2026');
    });

    test('deleção reduz a máscara dígito a dígito', () {
      final formatter = BrazilianDateInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '30/07/2026',
          selection: TextSelection.collapsed(offset: 10),
        ),
        const TextEditingValue(
          text: '30/07/202',
          selection: TextSelection.collapsed(offset: 9),
        ),
      );
      expect(result.text, '30/07/202');
    });

    test('cursor permanece ao final do texto formatado', () {
      final formatter = BrazilianDateInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '3007',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      expect(result.selection.baseOffset, result.text.length);
    });
  });
}
