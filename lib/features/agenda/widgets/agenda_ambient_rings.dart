import 'dart:math' as math;

import 'package:flutter/material.dart';

/// MASTER REFERENCE — LUZ DE AMBIENTE DA COMPOSIÇÃO.
///
/// A referência (`Mockup da Agenda OPPER PRO.png`, 1586×992) não tem um fundo vazio: o
/// corpo usinado recebe DOIS ARCOS DOURADOS de grande raio, quase todos fora
/// da tela, que funcionam como luz de ambiente do console. São eles que dão o
/// acabamento premium e — principalmente — preenchem a área abaixo do painel
/// AGENDA DO DIA, que sem eles pareceria "vazio".
///
/// Medidos por ajuste de círculo sobre a própria tinta da MASTER:
///
///   arco A (topo):  centro (1244, -637)  raio 799   visível 110° → 126°
///   arco B (esq.):  centro (  12, 1161)  raio 467   visível -77° →   2°
///
/// Coordenadas em pixels da CAIXA DE CONTEÚDO da MASTER (x46→1551, y14→971),
/// que é exatamente o `size` deste `CustomPaint`. Tudo escala junto com a
/// composição (fator = largura / 1506), de modo que a luz acompanha a MASTER em
/// qualquer tamanho de janela.
class AgendaAmbientRings extends StatelessWidget {
  const AgendaAmbientRings({super.key});

  /// Largura da caixa de conteúdo da MASTER (x46→1551).
  static const double masterContentWidth = 1506.0;

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(painter: _AmbientRingsPainter(), size: Size.infinite),
    );
  }
}

class _AmbientRingsPainter extends CustomPainter {
  const _AmbientRingsPainter();

  /// Dourado da luz de ambiente (a tinta medida na MASTER chega a
  /// ~rgb(252, 227, 133) no ponto mais quente do arco).
  static const Color _core = Color(0xFFFFC65C);

  /// Nº de segmentos do núcleo do arco. O arco é traçado em segmentos para que
  /// a luz possa NASCER e MORRER ao longo dele (entrada/saída suaves), sem
  /// depender de um gradiente angular — o resultado é o mesmo e não fica preso
  /// às convenções de ângulo do `SweepGradient`.
  static const int _segments = 56;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final k = size.width / AgendaAmbientRings.masterContentWidth;

    // Arco A — topo, centro acima da tela.
    _paintRing(canvas, k, const Offset(1198, -651), 799, 108, 128);
    // O arco B (rodapé) foi removido: no enquadramento real da janela ele
    // aparecia como um risco dourado solto no canto inferior esquerdo, fora do
    // papel. Sem ele a luz de ambiente continua existindo no topo, sem
    // elementos decorativos quebrados na base da tela.
  }

  /// Desenha UM arco com as MESMAS camadas de emissão dos LEDs do console:
  /// halo largo, halo médio e núcleo. O núcleo é traçado em segmentos com
  /// perfil de intensidade, de modo que o arco nunca aparece "cortado".
  void _paintRing(
    Canvas canvas,
    double k,
    Offset center,
    double radius,
    double startDeg,
    double endDeg,
  ) {
    final a0 = _deg(startDeg);
    final a1 = _deg(endDeg);
    final rect = Rect.fromCircle(
      center: Offset(center.dx * k, center.dy * k),
      radius: radius * k,
    );

    // 1 — halo largo (a luz que vaza no chassi).
    canvas.drawArc(
      rect,
      a0,
      a1 - a0,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 34 * k
        ..strokeCap = StrokeCap.round
        ..color = _core.withValues(alpha: 0.085)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 20 * k),
    );
    // 2 — emissão.
    canvas.drawArc(
      rect,
      a0,
      a1 - a0,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * k
        ..strokeCap = StrokeCap.round
        ..color = _core.withValues(alpha: 0.18)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * k),
    );
    // 3 — núcleo (o filamento de luz), com entrada e saída suaves.
    final total = a1 - a0;
    final step = total / _segments;
    for (var i = 0; i < _segments; i++) {
      final t = (i + 0.5) / _segments;
      final alpha = _intensityAt(t);
      if (alpha <= 0.01) {
        continue;
      }
      canvas.drawArc(
        rect,
        a0 + step * i,
        step * 1.15,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * k
          ..strokeCap = StrokeCap.butt
          ..color = _core.withValues(alpha: 0.82 * alpha),
      );
    }
  }

  /// Perfil de intensidade do núcleo: sobe rápido no início, permanece cheio e
  /// cai no fim — nenhuma ponta aparece como um corte seco.
  static double _intensityAt(double t) {
    const fadeIn = 0.14;
    const fadeOut = 0.12;
    if (t < fadeIn) {
      return t / fadeIn;
    }
    if (t > 1 - fadeOut) {
      return (1 - t) / fadeOut;
    }
    return 1;
  }

  static double _deg(double degrees) => degrees * math.pi / 180;

  @override
  bool shouldRepaint(covariant _AmbientRingsPainter oldDelegate) => false;
}
