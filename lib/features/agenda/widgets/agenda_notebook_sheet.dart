import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';

/// FOLHA DE CADERNO DO OPPER PRO — o acabamento compartilhado pelas vistas de
/// DIA e MÊS.
///
/// A referência aprovada (`Mockup da Agenda OPPER PRO`, 1586×992) desenha a
/// página com quatro elementos, e são eles que esta peça reproduz:
///
///   1. PAPEL — preto com grão fino, fibras horizontais quase invisíveis e
///      vinheta nas bordas (nada de linhas de caderno desenhadas);
///   2. ENCADERNAÇÃO — argolas douradas na LOMBADA ESQUERDA: cada volta é um
///      aro largo e baixo de arame fino que ATRAVESSA a borda do papel;
///   3. COSTURA — o ponto que fecha o caderno, na margem interna, em fio
///      encerado e sem brilho;
///   4. CORTE DOURADO — a fita de ouro que fecha o bloco de páginas na borda
///      direita.
///
/// Nada aqui é enfeite solto: cada peça existe para a folha ler como objeto
/// físico. Por isso as duas vistas usam a MESMA peça — a identidade do módulo
/// é uma só.
class AgendaNotebookSheet extends StatelessWidget {
  const AgendaNotebookSheet({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderAlpha = 0.26,
    this.radius = 8,
  });

  /// Largura da lombada esquerda (o canal escuro por trás das argolas).
  ///
  /// A referência mede 25px de canal até a borda do papel; a argola nasce
  /// 12px ANTES dessa borda, sobre o canal, e por isso a faixa desenhada usa
  /// [coilReach].
  static const double spineWidth = 38.0;

  /// Borda do papel dentro da lombada (onde o ouro da folha começa).
  /// MEDIDO no master: o fio neutro cai em x509–510 com a folha em x482.
  static const double spineEdge = 27.0;

  /// Alcance das argolas. Na referência o aro ATRAVESSA a borda do papel:
  /// começa 12px ANTES dela (sobre o canal escuro) e termina 25px depois —
  /// é o que faz a argola ler como encadernação, não como adesivo na folha.
  static const double coilReach = 58.0;

  /// Passo das argolas: a referência mostra 13 voltas na altura da folha, com
  /// 62px entre centros (medido: 140, 203, 264, 327, 389, 452, 516, 578, 640,
  /// 702, 764, 826, 887).
  static const double coilPitch = 62.0;

  /// Largura do corte dourado na borda DIREITA. O mockup desenha DOIS fios:
  /// o fio interno de 3px (x 1528→1530) e, 7px depois, a FITA de ouro de 20px
  /// (x 1538→1557). Somados, ocupam os últimos 30px da folha.
  static const double goldEdgeWidth = 30.0;

  /// Papel da folha (amostrado: #060608–#0B0A0D).
  static const Color paper = Color(0xFF070709);
  static const Color paperEdge = Color(0xFF1A1715);

  final Widget child;
  final EdgeInsets padding;
  final double borderAlpha;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          ...AgendaProTokens.hardwareDepth(stacks: 1),
          BoxShadow(
            color: AgendaProTokens.primaryAction.withValues(alpha: 0.04),
            blurRadius: 18,
            spreadRadius: -6,
            offset: Offset.zero,
          ),
        ],
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF08080A), paper, Color(0xFF0C0B0D)],
          stops: [0.0, 0.35, 1.0],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: _PaperTexture()),
          // BORDA DA FOLHA — os fios neutros de topo e base (o ouro fica só
          // na borda direita e nas argolas, como no mockup).
          Positioned.fill(child: _SheetFrame(alpha: borderAlpha)),
          Padding(padding: padding, child: child),
          // ENCADERNAÇÃO — argolas douradas na LOMBADA ESQUERDA, por cima da
          // folha: a volta de metal atravessa a borda do papel.
          const Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: coilReach,
            child: _Spine(),
          ),
          // Corte dourado do bloco de páginas, na borda DIREITA.
          const Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: goldEdgeWidth,
            child: _GildedEdge(),
          ),
        ],
      ),
    );
  }
}

/// BORDA DA FOLHA — o contorno físico da página, medido no mockup:
///
///   • TOPO: fio neutro de 1px (#202022) em y=25, sobre o papel;
///   • BASE: faixa escura de 6px (a espessura do bloco) e, embaixo dela, o
///     fio de 1px (#3A3A3A) em y=970;
///   • CANTOS: arredondados em ~6px — o fio acompanha a curva.
///
/// O ouro NÃO corre nestas bordas: no original ele existe apenas nas argolas
/// e no corte dourado da direita. Pintar ouro no contorno inteiro era o que
/// deixava a folha com cara de moldura em vez de papel.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.alpha});

  final double alpha;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(painter: _SheetFramePainter(alpha: alpha)),
    );
  }
}

class _SheetFramePainter extends CustomPainter {
  const _SheetFramePainter({required this.alpha});

  final double alpha;

  /// Espessura da pilha de páginas visível na base (mockup: y964→969).
  static const double _stack = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // TOPO — fio de 1px. A luz bate na quina de cima da folha. `borderAlpha`
    // chega como 0.30 na vista de DIA (a referência do fio), então o fator
    // apenas normaliza as demais chamadas para a mesma densidade.
    final topLine = (alpha / 0.30 * 0.85).clamp(0.0, 1.0);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 1),
      Paint()..color = const Color(0xFF202022).withValues(alpha: topLine),
    );
    // Faixa de papel abaixo do fio, um tom acima do miolo: a quina pega luz.
    canvas.drawRect(
      Rect.fromLTWH(0, 1, size.width, 4),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x14FFFFFF), Color(0x00FFFFFF)],
        ).createShader(Rect.fromLTWH(0, 1, size.width, 4)),
    );

    // BASE — a pilha de páginas: sombra curta antes do fio de baixo.
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - _stack - 1, size.width, _stack),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xB3000000)],
        ).createShader(
          Rect.fromLTWH(0, size.height - _stack - 1, size.width, _stack),
        ),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 1, size.width, 1),
      Paint()..color = const Color(0xFF3A3A3A),
    );
  }

  @override
  bool shouldRepaint(covariant _SheetFramePainter oldDelegate) =>
      oldDelegate.alpha != alpha;
}

/// Textura da folha: grão determinístico, fibras e vinheta. Desenhada por
/// código — sem asset, sem imagem pesada, sem animação.
///
/// O contraste é preservado: nenhum ponto claro passa de 8% de alfa sobre o
/// papel #070709, então a tinta dos compromissos continua com folga de leitura.
class _PaperTexture extends StatelessWidget {
  const _PaperTexture();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(painter: _PaperGrainPainter()),
    );
  }
}

class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter();

  /// Semente FIXA: a mesma folha tem sempre a mesma textura (nada de ruído
  /// animado repintando a cada frame).
  static const int _seed = 20261021;

  /// Densidade do grão por megapixel de folha.
  static const double _specklesPerMegapixel = 1400.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final random = math.Random(_seed);
    final count =
        ((size.width * size.height) / 1000000 * _specklesPerMegapixel).round();

    final light = Paint()..style = PaintingStyle.fill;
    final dark = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final dx = random.nextDouble() * size.width;
      final dy = random.nextDouble() * size.height;
      final radius = 0.35 + random.nextDouble() * 0.35;
      final isLight = random.nextBool();
      light.color = const Color(0xFFFFFFFF).withValues(
        alpha: 0.020 + random.nextDouble() * 0.035,
      );
      dark.color = const Color(0xFF000000).withValues(
        alpha: 0.045 + random.nextDouble() * 0.055,
      );
      canvas.drawCircle(
        Offset(dx, dy),
        isLight ? radius : radius * 1.25,
        isLight ? light : dark,
      );
    }

    // FIBRAS — linhas horizontais quase invisíveis, só para o papel não ser
    // uma superfície lisa.
    final fiber = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.014)
      ..strokeWidth = 0.6;
    for (var y = 6.0; y < size.height; y += 11.0) {
      final wobble = (y * 0.37) % 9;
      canvas.drawLine(Offset(wobble, y), Offset(size.width, y), fiber);
    }

    // VINHETA — bordas mais densas, centro livre (foco na leitura).
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.06, -0.10),
          radius: 1.05,
          colors: [Color(0x00000000), Color(0x22000000), Color(0x55000000)],
          stops: [0.45, 0.82, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    // Encadernação: no mockup a folha CLAREIA 3→27px a partir da borda (curva
    // do papel na dobra) — quem desenha essa luz é o `_SpinePainter`. Aqui só
    // sobra a sombra que a folha projeta do lado oposto.
    canvas.drawRect(
      Rect.fromLTWH(size.width - 22, 0, 22, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0x00000000), Color(0x3D000000)],
        ).createShader(Rect.fromLTWH(size.width - 22, 0, 22, size.height)),
    );

    // COSTURA — a linha de ponto que fecha o caderno. No mockup ela corre a
    // 14px da borda do papel (x=523), com passo de 11px e pingo de 5px, num
    // fio claro que chega a ~56 de brilho sobre papel de 9. Sem brilho: é
    // linha encerada, não ouro.
    final stitchX = AgendaNotebookSheet.spineEdge + 14;
    if (stitchX < size.width) {
      final thread = Paint()
        ..color = const Color(0xFFC9B486).withValues(alpha: 0.22)
        ..strokeWidth = 1.0;
      for (var y = 18.0; y < size.height - 12; y += 11.0) {
        canvas.drawLine(Offset(stitchX, y), Offset(stitchX, y + 5), thread);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) => false;
}

/// ENCADERNAÇÃO DOURADA na LOMBADA ESQUERDA da folha.
///
/// A referência não desenha uma fita de ouro: desenha ARGOLAS. Cada volta
/// aparece como um ARO largo e baixo de arame fino, chapado de ouro, que
/// ATRAVESSA a borda do papel e se repete a cada 62px.
class _Spine extends StatelessWidget {
  const _Spine();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(painter: _SpinePainter()),
    );
  }
}

class _SpinePainter extends CustomPainter {
  const _SpinePainter();

  static const double _edge = AgendaNotebookSheet.spineEdge;
  static const double _pitch = AgendaNotebookSheet.coilPitch;

  /// ARGOLA da referência, medida no mockup pixel a pixel (mapa 1:1):
  /// aro LARGO e BAIXO de **40×15**, arame de **4,4px** e **6px de vão**
  /// entre as duas linhas. O aro NASCE 11px ANTES da borda do papel — a
  /// curva esquerda encaixa na lombada — e termina 29px sobre a folha.
  /// As duas linhas de ouro são as LINHAS SUPERIOR e INFERIOR desse mesmo
  /// aro (modelo duplo), não duas argolas separadas.
  static const double _coilLeft = _edge - 11.0;
  static const double _coilWidth = 40.0;
  static const double _coilHeight = 15.0;
  static const double _wire = 4.4;

  /// OURO da referência, amostrado no próprio arame do mockup: núcleo do
  /// brilho em #E6CB50 no alto de CADA linha, meio-tom #D5AC3A e face
  /// inferior em #5C4408. É esse degradê curto e repetido que dá VOLUME.
  static const Color _goldMid = Color(0xFFD5AC3A);
  static const Color _goldLight = Color(0xFFE6CB50);
  static const Color _goldShade = Color(0xFF5C4408);
  static const Color _goldDark = Color(0xFF6B4E0A);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final body = Rect.fromLTWH(0, 0, size.width, size.height);

    // 1. CANAL — o fundo do caderno por trás da argola.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, _edge, size.height),
      Paint()..color = const Color(0xFF050506),
    );
    // Sombra que o bloco de páginas projeta no canal.
    canvas.drawRect(
      Rect.fromLTWH(_edge - 14, 0, 14, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0x00000000), Color(0x99000000)],
        ).createShader(Rect.fromLTWH(_edge - 14, 0, 14, size.height)),
    );

    // 2. BORDA DO PAPEL — fio NEUTRO de 2px. No mockup esta borda não é
    //    dourada: é um fio cinza (x509→510, #3A3A3A–#4D4D4D) que marca o
    //    corte da folha; o ouro está nas argolas, que atravessam esse fio.
    canvas.drawRect(
      Rect.fromLTWH(_edge - 1, 0, 2, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF2C2C2E),
            Color(0xFF4A4A4C),
            Color(0xFF3E3E40),
            Color(0xFF2E2E30),
          ],
          stops: [0.0, 0.24, 0.62, 1.0],
        ).createShader(body),
    );

    // 2b. LUZ DA DOBRA — o papel curva na encadernação e pega luz 3→27px
    //     para dentro (mockup: papel 9, pico 37 em x=523). É essa faixa clara
    //     que dá a curvatura da folha perto das argolas.
    final foldLight = Rect.fromLTWH(_edge + 1, 0, 16, size.height);
    canvas.drawRect(
      foldLight,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0x01FFFFFF),
            Color(0x07FFFFFF),
            Color(0x0AFFFFFF),
            Color(0x03FFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: [0.0, 0.30, 0.55, 0.80, 1.0],
        ).createShader(foldLight),
    );

    // 3. ARGOLAS — a referência desenha cada volta como um ARO LARGO e BAIXO
    //    de arame grosso que ENCAIXA na lombada e cruza a borda do papel. A
    //    luz vem de cima: o alto de cada linha é claro e a face inferior,
    //    escura. No mockup o centro da PRIMEIRA volta fica 26,75px abaixo do
    //    topo da folha (aro 139→152 com a folha começando em 119) — daí 19,5.
    const first = 19.5;

    for (var top = first; top < size.height - _coilHeight - 2; top += _pitch) {
      _drawCoil(canvas, top);
    }
  }

  /// Desenha UMA argola: aro de fichário (lados retos, pontas
  /// semicirculares), arame com volume metálico repetido nas duas linhas,
  /// brilho nas curvas e assentamento com sombra — como no mockup.
  /// INTENSIDADE DO ARO — o mockup desenha as argolas a ~40% do brilho que o
  /// metal tinha na primeira versão desta peça. Amostra 1:1 das colunas da
  /// lombada no master: papel 9, pico 27 em x=523. O aro é um brilho BAIXO
  /// sobre o papel, não uma fita dourada. O fator abaixo devolve exatamente
  /// essa densidade; sem ele a lombada virava uma faixa acesa.
  static const double _coilOpacity = 0.40;

  void _drawCoil(Canvas canvas, double top) {
    canvas.saveLayer(
      Rect.fromLTWH(0, top - 4, AgendaNotebookSheet.coilReach, _coilHeight + 8),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: _coilOpacity),
    );
    final outer = Rect.fromLTWH(_coilLeft, top, _coilWidth, _coilHeight);
    // EIXO do arame: o traço de largura `_wire` corre no meio da linha, então
    // o contorno externo do metal cai exatamente em `outer`.
    final axis = outer.deflate(_wire / 2);
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(axis, Radius.circular(axis.height / 2)),
      );

    // 1. ASSENTAMENTO — sombra curta e difusa deslocada para baixo: a argola
    //    apoia sobre o papel e projeta sombra sobre ele.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _wire + 1.6
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.7),
    );

    // 2. BLOOM — o mockup tem halo quente de 1–2px em volta do núcleo
    //    brilhante; sem ele a peça fica "desenhada" em vez de metálica.
    //    Discreto: halo forte invade o furo, apaga o vão escuro do aro e
    //    levanta a cauda direita (na referência a ponta cai a quase zero).
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _wire + 2.2
        ..color = const Color(0x16E7CB52)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.7),
    );

    // 3. METAL — degradê vertical repetido DUAS vezes (uma por linha do aro):
    //    face de cima escura, núcleo claro, alma dourada e queda para o
    //    escuro. É a luz vinda de cima no mockup.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _wire
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _goldDark,
            _goldLight,
            _goldMid,
            _goldShade,
            _goldShade,
            _goldLight,
            _goldMid,
            _goldDark,
          ],
          stops: [0.0, 0.07, 0.19, 0.29, 0.71, 0.79, 0.90, 1.0],
        ).createShader(outer),
    );

    // 4. ESPECULAR — faixa ADITIVA ao longo do arame. A média dos 13 aros dá o
    //    ponto mais claro entre 60% e 67% da largura (#F7F7F6 ≈ 247,232,120),
    //    contra 230 do metal no mesmo ponto. Soma alfa cheio em +16 de
    //    vermelho — a diferença exata medida no mockup. Nasce em 47,5% e
    //    morre em 72,5%, onde a queda direcional volta a assumir.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _wire
        ..blendMode = BlendMode.plus
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0x00101821),
            Color(0x8C101821),
            Color(0xD9101821),
            Color(0xFF101821),
            Color(0xF2101821),
            Color(0x7A101821),
            Color(0x00101821),
          ],
          stops: [0.475, 0.525, 0.575, 0.620, 0.675, 0.700, 0.725],
        ).createShader(outer),
    );

    // 5. QUEDA DIRECIONAL — o perfil da referência, medido PIXEL A PIXEL como
    //    média dos 13 aros do mockup (posição sobre o aro → brilho). O valor
    //    de cada parada é `1 - brilho/230`, ou seja, quanto de escuro cai
    //    sobre o metal em cada ponto:
    //
    //      borda 0,0  → bulbo em 0,05 (brilho máximo da curva esquerda)
    //      vale em 0,225–0,25 (aro na sombra, ~69 de brilho)
    //      sobe até 0,475 e fica limpo até 0,70 (platô do especular)
    //      cai de 0,725 a 1,0 (a ponta se apaga dentro do papel)
    //
    //    Uma parada por pixel: é o que reproduz o BULBO da curva esquerda e o
    //    vale estreito logo depois. Sem eles a argola lia como barra reta.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _wire
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xBF000000),
            Color(0x26000000),
            Color(0x00000000),
            Color(0x14000000),
            Color(0x64000000),
            Color(0x82000000),
            Color(0x95000000),
            Color(0xA2000000),
            Color(0xAD000000),
            Color(0xB3000000),
            Color(0xB1000000),
            Color(0xA2000000),
            Color(0x94000000),
            Color(0x83000000),
            Color(0x6F000000),
            Color(0x5F000000),
            Color(0x4C000000),
            Color(0x35000000),
            Color(0x1E000000),
            Color(0x08000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x13000000),
            Color(0x41000000),
            Color(0x72000000),
            Color(0x94000000),
            Color(0xA7000000),
            Color(0xB3000000),
            Color(0xBB000000),
            Color(0xC4000000),
            Color(0xCE000000),
            Color(0xDD000000),
            Color(0xEA000000),
            Color(0xF4000000),
          ],
          stops: [
            0.000,
            0.025,
            0.050,
            0.075,
            0.100,
            0.125,
            0.150,
            0.175,
            0.200,
            0.225,
            0.250,
            0.275,
            0.300,
            0.325,
            0.350,
            0.375,
            0.400,
            0.425,
            0.450,
            0.475,
            0.500,
            0.525,
            0.550,
            0.575,
            0.600,
            0.625,
            0.650,
            0.675,
            0.700,
            0.725,
            0.750,
            0.775,
            0.800,
            0.825,
            0.850,
            0.875,
            0.900,
            0.925,
            0.950,
            0.975,
            1.000,
          ],
        ).createShader(outer),
    );

    // 6. OURO DO BULBO — no mockup a curva esquerda é OURO SATURADO
    //    (#E7BA2E = 231,186,46), não o dourado pálido do arame. Multiplicar
    //    G/B deixa #E6CB50 exatamente nesse tom. Faixa estreita (0,05 a 0,10)
    //    porque o bulbo tem 2px: alargar aqui apaga o vale que vem depois.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _wire
        ..blendMode = BlendMode.multiply
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0x00FFEA93),
            Color(0xFFFFEA93),
            Color(0x8CFFEA93),
            Color(0x00FFEA93),
          ],
          stops: [0.020, 0.050, 0.075, 0.105],
        ).createShader(outer),
    );

    // 6. FURO — no mockup o vão entre as duas linhas é papel na sombra da
    //    argola (quase preto). Sem isso o aro fica vazado por onde o halo
    //    passou e perde o relevo.
    final hole = axis.deflate(_wire / 2);
    if (hole.height > 0.5 && hole.width > 0.5) {
      canvas.drawPath(
        Path()
          ..addRRect(
            RRect.fromRectAndRadius(hole, Radius.circular(hole.height / 2)),
          ),
        Paint()
          ..color = const Color(0xD9050402)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.6),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SpinePainter oldDelegate) => false;
}

/// CORTE DOURADO do bloco de páginas — o acabamento da borda DIREITA da
/// folha. Medido no mockup, são DOIS fios separados por papel escuro:
///
///   • FIO INTERNO — 3px de ouro (x 1528→1530, núcleo #EAC105), a 7px da fita;
///   • FITA — 20px de ouro (x 1538→1557), corpo #8D6104, brilho interno
///     #A3720B e lâmina clara #DAA91C na quina externa.
class _GildedEdge extends StatelessWidget {
  const _GildedEdge();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(painter: _GildedEdgePainter()),
    );
  }
}

class _GildedEdgePainter extends CustomPainter {
  const _GildedEdgePainter();

  /// Fio interno de ouro, encostado na esquerda do widget.
  static const double _ruleWidth = 3.0;
  /// Papel escuro entre o fio interno e a fita (mockup: x1531→1537).
  static const double _gap = 7.0;
  /// Largura da fita de ouro (mockup: 1538→1557).
  static const double _stackWidth = 20.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // 1. FIO INTERNO — 3px. Claro no meio, escuro nas laterais: é um fio
    //    batido, não um filete chapado.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, _ruleWidth, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF6B4B02), Color(0xFFEAC105), Color(0xFF8A6306)],
          stops: [0.0, 0.45, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, _ruleWidth, size.height)),
    );

    // 2. SOMBRA ENTRE OS DOIS FIOS — o vão é fundo, com sombra da fita.
    canvas.drawRect(
      Rect.fromLTWH(_ruleWidth, 0, _gap, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xCC000000), Color(0xF2000000)],
        ).createShader(Rect.fromLTWH(_ruleWidth, 0, _gap, size.height)),
    );

    final block = Rect.fromLTWH(
      _ruleWidth + _gap,
      0,
      _stackWidth,
      size.height,
    );

    // 3. FITA — corpo de ouro (#8D6104) com leve variação vertical: o corte
    //    é mais escuro nas pontas e mais quente no meio da altura.
    canvas.drawRect(
      block,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF7A5503),
            Color(0xFF8D6104),
            Color(0xFF915F02),
            Color(0xFF7A5503),
          ],
          stops: [0.0, 0.18, 0.78, 1.0],
        ).createShader(block),
    );

    // 4. BRILHO INTERNO (2px) — a quina onde a fita encosta no papel.
    canvas.drawRect(
      Rect.fromLTWH(block.left, 0, 2, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8A6311), Color(0xFFA3720B), Color(0xFF8A6311)],
          stops: [0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTWH(block.left, 0, 2, size.height)),
    );

    // 5. LÂMINA EXTERNA — 2px claros e 1,2px de lâmina viva (#DAA91C) na
    //    quina de fora, como no mockup (x1556).
    canvas.drawRect(
      Rect.fromLTWH(block.right - 3, 0, 2, size.height),
      Paint()..color = const Color(0xFF976904),
    );
    canvas.drawRect(
      Rect.fromLTWH(block.right - 1.2, 0, 1.2, size.height),
      Paint()..color = const Color(0xFFDAA91C),
    );
  }

  @override
  bool shouldRepaint(covariant _GildedEdgePainter oldDelegate) => false;
}
