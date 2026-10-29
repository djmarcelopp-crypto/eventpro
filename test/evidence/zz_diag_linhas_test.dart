import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DIAG linha a linha', (tester) async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await inter.load();
    await tester.pumpWidget(const SizedBox());
    const texts = [
      'Clientes e contatos',
      'Itens e serviços',
      'Propostas e valores',
      'Assinaturas e prazos',
      'Eventos e compromissos',
      'Receitas e despesas',
    ];
    for (final w in [96.7]) {
      for (final t in texts) {
        final out = <String>[];
        for (var s = 12.5; s >= 9; s -= 0.5) {
          final style = TextStyle(
            fontFamily: 'Inter',
            fontSize: s,
            fontWeight: FontWeight.w400,
            height: 1.25,
          );
          final tp = TextPainter(
            text: TextSpan(text: t, style: style),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: w);
          var widest = 0.0;
          for (final word in t.split(' ')) {
            final wp = TextPainter(
              text: TextSpan(text: word, style: style),
              textDirection: TextDirection.ltr,
            )..layout();
            if (wp.width > widest) widest = wp.width;
          }
          out.add(
            '${s.toStringAsFixed(1)}: L${tp.computeLineMetrics().length} '
            'w${tp.width.toStringAsFixed(0)} max${widest.toStringAsFixed(0)}',
          );
        }
        stdout.writeln('DIAG "$t" -> ${out.join(' | ')}');
      }
    }
  });
}
