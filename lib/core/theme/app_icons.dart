import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Sistema centralizado de ícones lineares premium do OPPER PRO.
///
/// Ícones desenhados via [CustomPainter] com traço único e grade 24×24,
/// seguindo a identidade premium (grafite, dourado discreto, minimalista).
/// Substituem o uso direto de `Icons.*` do Material nos pontos de destaque
/// (navegação, topo e módulo Contratos) mantendo dimensões e funções iguais.
enum AppIconGlyph {
  /// Navegação / dashboard — grade de 4 quadrados.
  operations,

  /// PLAY — estrela de 4 pontas.
  play,

  /// WhatsApp — balão de conversa com ponta (integração D1).
  whatsapp,

  /// DJ PRO AI — headphones com símbolo triangular dourado (identidade do
  /// assistente 3D).
  djPro,

  /// Clientes — duas pessoas.
  clients,

  /// Catálogo — caixa/embalagem.
  catalog,

  /// Orçamentos — documento com moeda.
  quotes,

  /// Agenda — calendário.
  agenda,

  /// Financeiro — carteira.
  financial,

  /// Estoque — caixa/box tridimensional minimalista (inventário).
  equipment,

  /// Manutenção — chave de fenda.
  maintenance,

  /// Caixa simples — item de inventário.
  box,

  /// Pilha de camadas — quantidade em estoque.
  stack,

  /// Funil — filtros.
  filter,

  /// Equipe — três pessoas.
  team,

  /// Logística — caminhão.
  logistics,

  /// Contratos — documento legal.
  contracts,

  /// Configurações — engrenagem.
  settings,

  /// Biblioteca de cláusulas — livro aberto.
  library,

  /// Documento / modelos de contrato — arquivo com texto.
  documents,

  /// PDF — documento com download.
  pdf,

  /// Editar — lápis.
  edit,

  /// Adicionar — sinal de mais.
  add,

  /// Duplicar — dois quadrados sobrepostos.
  copy,

  /// Reordenar para cima.
  arrowUp,

  /// Reordenar para baixo.
  arrowDown,

  /// Remover — X.
  remove,

  /// Remover item — lixeira.
  trash,

  /// Visualizar — olho.
  eye,

  /// Ocultar — olho com corte.
  eyeOff,

  /// Buscar — lupa.
  search,

  /// Categoria — etiqueta.
  tag,

  /// Documento congelado — cadeado.
  lock,

  /// Informação — círculo com "i".
  info,

  /// Abrir em nova janela — quadrado com seta.
  openInNew,

  /// Cancelar — círculo com X.
  cancel,

  /// Lista ordenada de cláusulas.
  list,

  /// Status ativo — interruptor ligado.
  toggleOn,

  /// Status inativo — interruptor desligado.
  toggleOff,

  /// Enviar / aguardando assinatura — avião de papel.
  send,

  /// Assinado — selo com check.
  checkSeal,

  /// Expirado — calendário com X.
  calendarX,

  /// Indicador de avanço — chevron à direita.
  chevronRight,

  /// Visualização Premium — moldura de imagem com cena (render conceitual).
  visualPreview,
}

/// Widget de ícone premium desenhado à mão (traço linear consistente).
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.glyph, {
    super.key,
    this.color = AppColors.white,
    this.size = 24,
  });

  final AppIconGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _AppIconPainter(glyph: glyph, color: color),
    );
  }
}

class _AppIconPainter extends CustomPainter {
  const _AppIconPainter({required this.glyph, required this.color});

  final AppIconGlyph glyph;
  final Color color;

  static const double _stroke = 1.8;

  Paint get _strokePaint => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = _stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(scale, scale);
    final path = _pathFor(glyph);
    canvas.drawPath(path, _strokePaint);
    canvas.restore();
  }

  Path _pathFor(AppIconGlyph glyph) {
    switch (glyph) {
      case AppIconGlyph.operations:
        return _operations();
      case AppIconGlyph.play:
        return _play();
      case AppIconGlyph.whatsapp:
        return _whatsapp();
      case AppIconGlyph.djPro:
        return _djPro();
      case AppIconGlyph.clients:
        return _clients();
      case AppIconGlyph.catalog:
        return _catalog();
      case AppIconGlyph.quotes:
        return _quotes();
      case AppIconGlyph.agenda:
        return _agenda();
      case AppIconGlyph.financial:
        return _financial();
      case AppIconGlyph.equipment:
        return _equipment();
      case AppIconGlyph.maintenance:
        return _maintenance();
      case AppIconGlyph.box:
        return _box();
      case AppIconGlyph.stack:
        return _stack();
      case AppIconGlyph.filter:
        return _filter();
      case AppIconGlyph.team:
        return _team();
      case AppIconGlyph.logistics:
        return _logistics();
      case AppIconGlyph.contracts:
        return _contracts();
      case AppIconGlyph.settings:
        return _settings();
      case AppIconGlyph.library:
        return _library();
      case AppIconGlyph.documents:
        return _documents();
      case AppIconGlyph.pdf:
        return _pdf();
      case AppIconGlyph.edit:
        return _edit();
      case AppIconGlyph.add:
        return _add();
      case AppIconGlyph.copy:
        return _copy();
      case AppIconGlyph.arrowUp:
        return _arrowUp();
      case AppIconGlyph.arrowDown:
        return _arrowDown();
      case AppIconGlyph.remove:
        return _remove();
      case AppIconGlyph.trash:
        return _trash();
      case AppIconGlyph.eye:
        return _eye();
      case AppIconGlyph.eyeOff:
        return _eyeOff();
      case AppIconGlyph.search:
        return _search();
      case AppIconGlyph.tag:
        return _tag();
      case AppIconGlyph.lock:
        return _lock();
      case AppIconGlyph.info:
        return _info();
      case AppIconGlyph.openInNew:
        return _openInNew();
      case AppIconGlyph.cancel:
        return _cancel();
      case AppIconGlyph.list:
        return _list();
      case AppIconGlyph.toggleOn:
        return _toggleOn();
      case AppIconGlyph.toggleOff:
        return _toggleOff();
      case AppIconGlyph.send:
        return _send();
      case AppIconGlyph.checkSeal:
        return _checkSeal();
      case AppIconGlyph.calendarX:
        return _calendarX();
      case AppIconGlyph.chevronRight:
        return _chevronRight();
      case AppIconGlyph.visualPreview:
        return _visualPreview();
    }
  }

  Path _operations() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 3.5, 7, 7),
          const Radius.circular(1.5),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(13.5, 3.5, 7, 7),
          const Radius.circular(1.5),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 13.5, 7, 7),
          const Radius.circular(1.5),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(13.5, 13.5, 7, 7),
          const Radius.circular(1.5),
        ),
      );
  }

  Path _play() {
    return Path()
      ..moveTo(12, 2.5)
      ..lineTo(14.4, 9.6)
      ..lineTo(21.5, 12)
      ..lineTo(14.4, 14.4)
      ..lineTo(12, 21.5)
      ..lineTo(9.6, 14.4)
      ..lineTo(2.5, 12)
      ..lineTo(9.6, 9.6)
      ..close();
  }

  /// WHATSAPP (D1) — balão de conversa com ponta e traço de texto na grade
  /// 24×24, traço único.
  Path _whatsapp() {
    return Path()
      ..moveTo(4.5, 5)
      ..lineTo(19.5, 5)
      ..lineTo(19.5, 15)
      ..lineTo(10.5, 15)
      ..lineTo(6, 19.5)
      ..lineTo(6.6, 15)
      ..lineTo(4.5, 15)
      ..close()
      ..moveTo(7.5, 10)
      ..lineTo(16.5, 10);
  }

  /// DJ PRO AI — arco de headphones sobre um triângulo central (o símbolo do
  /// assistente), traço único na grade 24×24.
  Path _djPro() {
    return Path()
      // Arco do headphone (headband).
      ..moveTo(5.5, 13.2)
      ..cubicTo(5.5, 8.2, 8.2, 5.2, 12, 5.2)
      ..cubicTo(15.8, 5.2, 18.5, 8.2, 18.5, 13.2)
      // Earcup esquerdo.
      ..moveTo(5.5, 13.2)
      ..cubicTo(5.5, 15.4, 6.6, 16.6, 7.8, 16.6)
      ..cubicTo(9, 16.6, 9.6, 15.6, 9.6, 14.2)
      // Earcup direito.
      ..moveTo(18.5, 13.2)
      ..cubicTo(18.5, 15.4, 17.4, 16.6, 16.2, 16.6)
      ..cubicTo(15, 16.6, 14.4, 15.6, 14.4, 14.2)
      // Símbolo triangular central.
      ..moveTo(12, 10.4)
      ..lineTo(13.6, 13.4)
      ..lineTo(10.4, 13.4)
      ..close();
  }

  Path _clients() {
    return Path()
      ..addOval(Rect.fromCircle(center: const Offset(8.5, 8), radius: 3.2))
      ..moveTo(3.2, 19.5)
      ..cubicTo(3.2, 15.5, 6.5, 13.5, 8.5, 13.5)
      ..cubicTo(10.5, 13.5, 13.8, 15.5, 13.8, 19.5)
      ..addOval(Rect.fromCircle(center: const Offset(16.5, 8.5), radius: 2.4))
      ..moveTo(15, 13.2)
      ..cubicTo(19.5, 14.6, 21, 17.6, 21, 19.5);
  }

  Path _catalog() {
    return Path()
      ..moveTo(5, 10.5)
      ..lineTo(12, 5.5)
      ..lineTo(19, 10.5)
      ..moveTo(5, 10.5)
      ..lineTo(5, 18.5)
      ..lineTo(19, 18.5)
      ..lineTo(19, 10.5)
      ..moveTo(12, 5.5)
      ..lineTo(12, 18.5);
  }

  Path _quotes() {
    return Path()
      ..moveTo(6, 3.5)
      ..lineTo(14, 3.5)
      ..lineTo(18, 7.5)
      ..lineTo(18, 20.5)
      ..lineTo(6, 20.5)
      ..close()
      ..moveTo(14, 3.5)
      ..lineTo(14, 7.5)
      ..lineTo(18, 7.5)
      ..moveTo(9, 11)
      ..lineTo(15, 11)
      ..moveTo(9, 14)
      ..lineTo(15, 14)
      ..addOval(Rect.fromCircle(center: const Offset(12, 17.3), radius: 1.7));
  }

  Path _agenda() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 6, 16, 15),
          const Radius.circular(2.5),
        ),
      )
      ..moveTo(4, 10)
      ..lineTo(20, 10)
      ..moveTo(8.5, 3.5)
      ..lineTo(8.5, 7)
      ..moveTo(15.5, 3.5)
      ..lineTo(15.5, 7);
  }

  Path _financial() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 7.5, 17, 11),
          const Radius.circular(2.5),
        ),
      )
      ..moveTo(3.5, 10.5)
      ..lineTo(6, 6.5)
      ..lineTo(18, 6.5)
      ..lineTo(20.5, 10.5)
      ..moveTo(13, 7.5)
      ..lineTo(13, 18.5)
      ..addOval(Rect.fromCircle(center: const Offset(17, 13), radius: 1.4));
  }

  Path _equipment() {
    return Path()
      ..moveTo(4, 9)
      ..lineTo(12, 5)
      ..lineTo(20, 9)
      ..lineTo(20, 20)
      ..lineTo(12, 20)
      ..lineTo(4, 20)
      ..close()
      ..moveTo(4, 9)
      ..lineTo(12, 13)
      ..lineTo(20, 9)
      ..moveTo(12, 5)
      ..lineTo(12, 13)
      ..lineTo(12, 20);
  }

  Path _maintenance() {
    return Path()
      ..moveTo(14.7, 6.3)
      ..arcToPoint(
        const Offset(14.7, 7.7),
        radius: const Radius.circular(1),
        largeArc: false,
        clockwise: false,
      )
      ..lineTo(16.3, 9.3)
      ..arcToPoint(
        const Offset(17.7, 9.3),
        radius: const Radius.circular(1),
        largeArc: false,
        clockwise: false,
      )
      ..lineTo(21.47, 5.53)
      ..arcToPoint(
        const Offset(13.53, 13.47),
        radius: const Radius.circular(6),
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(6.62, 20.38)
      ..arcToPoint(
        const Offset(3.62, 17.38),
        radius: const Radius.circular(2.12),
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(10.53, 10.47)
      ..arcToPoint(
        const Offset(18.47, 2.53),
        radius: const Radius.circular(6),
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(14.71, 6.29)
      ..close();
  }

  Path _box() {
    return Path()
      ..moveTo(4, 6.5)
      ..lineTo(20, 6.5)
      ..lineTo(20, 20.5)
      ..lineTo(4, 20.5)
      ..close()
      ..moveTo(4, 11)
      ..lineTo(20, 11)
      ..moveTo(12, 11)
      ..lineTo(12, 20.5);
  }

  Path _stack() {
    return Path()
      ..moveTo(4, 8.5)
      ..lineTo(12, 5)
      ..lineTo(20, 8.5)
      ..lineTo(12, 12)
      ..close()
      ..moveTo(4, 13.5)
      ..lineTo(12, 10)
      ..lineTo(20, 13.5)
      ..lineTo(12, 17)
      ..close()
      ..moveTo(4, 18.5)
      ..lineTo(12, 15)
      ..lineTo(20, 18.5)
      ..lineTo(12, 22)
      ..close();
  }

  Path _filter() {
    return Path()
      ..moveTo(3.5, 5)
      ..lineTo(20.5, 5)
      ..lineTo(13.5, 12.5)
      ..lineTo(13.5, 19)
      ..lineTo(10.5, 17.5)
      ..lineTo(10.5, 12.5)
      ..close();
  }

  Path _team() {
    return Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 5.5), radius: 2.1))
      ..moveTo(8.8, 10.5)
      ..cubicTo(9.2, 8.2, 10.4, 7, 12, 7)
      ..cubicTo(13.6, 7, 14.8, 8.2, 15.2, 10.5)
      ..addOval(Rect.fromCircle(center: const Offset(6.5, 12.5), radius: 2.3))
      ..moveTo(2.6, 20)
      ..cubicTo(2.6, 16.4, 4.5, 14.2, 6.5, 14.2)
      ..cubicTo(8.5, 14.2, 10.4, 16.4, 10.4, 20)
      ..addOval(Rect.fromCircle(center: const Offset(17.5, 12.5), radius: 2.3))
      ..moveTo(13.6, 20)
      ..cubicTo(13.6, 16.4, 15.5, 14.2, 17.5, 14.2)
      ..cubicTo(19.5, 14.2, 21.4, 16.4, 21.4, 20);
  }

  Path _logistics() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 7, 14, 9),
          const Radius.circular(1.5),
        ),
      )
      ..moveTo(17, 9.5)
      ..lineTo(21, 9.5)
      ..lineTo(21, 16)
      ..lineTo(17, 16)
      ..moveTo(17, 12)
      ..lineTo(19, 12)
      ..addOval(Rect.fromCircle(center: const Offset(7, 18.4), radius: 1.9))
      ..addOval(Rect.fromCircle(center: const Offset(17.5, 18.4), radius: 1.9));
  }

  Path _contracts() {
    return Path()
      ..moveTo(6, 3.5)
      ..lineTo(14, 3.5)
      ..lineTo(18, 7.5)
      ..lineTo(18, 20.5)
      ..lineTo(6, 20.5)
      ..close()
      ..moveTo(14, 3.5)
      ..lineTo(14, 7.5)
      ..lineTo(18, 7.5)
      ..moveTo(9, 11)
      ..lineTo(15, 11)
      ..moveTo(9, 14)
      ..lineTo(15, 14)
      ..moveTo(9, 17)
      ..lineTo(13, 17);
  }

  Path _settings() {
    final gear = Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3.4));
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final inner = Offset(
        12 + 5.6 * math.cos(angle),
        12 + 5.6 * math.sin(angle),
      );
      final outer = Offset(
        12 + 7.7 * math.cos(angle),
        12 + 7.7 * math.sin(angle),
      );
      gear.moveTo(inner.dx, inner.dy);
      gear.lineTo(outer.dx, outer.dy);
    }
    return gear;
  }

  Path _library() {
    return Path()
      ..moveTo(12, 6.2)
      ..cubicTo(10.2, 4.4, 7.8, 3.8, 4.5, 3.8)
      ..lineTo(3, 3.8)
      ..lineTo(3, 17.8)
      ..lineTo(4.5, 17.8)
      ..cubicTo(7.8, 17.8, 10.2, 18.4, 12, 20.2)
      ..cubicTo(13.8, 18.4, 16.2, 17.8, 19.5, 17.8)
      ..lineTo(21, 17.8)
      ..lineTo(21, 3.8)
      ..lineTo(19.5, 3.8)
      ..cubicTo(16.2, 3.8, 13.8, 4.4, 12, 6.2)
      ..close()
      ..moveTo(12, 6.2)
      ..lineTo(12, 20.2);
  }

  Path _documents() {
    return Path()
      ..moveTo(6, 3.5)
      ..lineTo(14, 3.5)
      ..lineTo(18, 7.5)
      ..lineTo(18, 20.5)
      ..lineTo(6, 20.5)
      ..close()
      ..moveTo(14, 3.5)
      ..lineTo(14, 7.5)
      ..lineTo(18, 7.5)
      ..moveTo(9, 11)
      ..lineTo(15, 11)
      ..moveTo(9, 14)
      ..lineTo(15, 14)
      ..moveTo(9, 17)
      ..lineTo(13, 17);
  }

  Path _pdf() {
    return Path()
      ..moveTo(6, 3.5)
      ..lineTo(14, 3.5)
      ..lineTo(18, 7.5)
      ..lineTo(18, 20.5)
      ..lineTo(6, 20.5)
      ..close()
      ..moveTo(14, 3.5)
      ..lineTo(14, 7.5)
      ..lineTo(18, 7.5)
      ..moveTo(12, 10)
      ..lineTo(12, 16.5)
      ..moveTo(9, 13.5)
      ..lineTo(12, 16.5)
      ..lineTo(15, 13.5);
  }

  Path _edit() {
    return Path()
      ..moveTo(17, 3)
      ..arcToPoint(
        const Offset(21, 7),
        radius: const Radius.circular(2.83),
        largeArc: true,
        clockwise: true,
      )
      ..lineTo(7.5, 20.5)
      ..lineTo(2, 22)
      ..lineTo(1.5, 16.5)
      ..close();
  }

  Path _add() {
    return Path()
      ..moveTo(12, 4)
      ..lineTo(12, 20)
      ..moveTo(4, 12)
      ..lineTo(20, 12);
  }

  Path _copy() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 9, 11, 11),
          const Radius.circular(1.5),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(9, 4, 11, 11),
          const Radius.circular(1.5),
        ),
      );
  }

  Path _arrowUp() {
    return Path()
      ..moveTo(12, 20)
      ..lineTo(12, 4)
      ..moveTo(5, 11)
      ..lineTo(12, 4)
      ..lineTo(19, 11);
  }

  Path _arrowDown() {
    return Path()
      ..moveTo(12, 4)
      ..lineTo(12, 20)
      ..moveTo(5, 13)
      ..lineTo(12, 20)
      ..lineTo(19, 13);
  }

  Path _remove() {
    return Path()
      ..moveTo(6, 6)
      ..lineTo(18, 18)
      ..moveTo(18, 6)
      ..lineTo(6, 18);
  }

  Path _trash() {
    return Path()
      ..moveTo(4.5, 6.5)
      ..lineTo(19.5, 6.5)
      ..moveTo(7.5, 6.5)
      ..lineTo(9, 4)
      ..lineTo(15, 4)
      ..lineTo(16.5, 6.5)
      ..moveTo(8, 6.5)
      ..lineTo(8.5, 20.5)
      ..lineTo(15.5, 20.5)
      ..lineTo(16, 6.5)
      ..moveTo(10.5, 10)
      ..lineTo(10.5, 17)
      ..moveTo(13.5, 10)
      ..lineTo(13.5, 17);
  }

  Path _eye() {
    return Path()
      ..moveTo(1.5, 12)
      ..cubicTo(4, 6.5, 8.5, 4, 12, 4)
      ..cubicTo(15.5, 4, 20, 6.5, 22.5, 12)
      ..cubicTo(20, 17.5, 15.5, 20, 12, 20)
      ..cubicTo(8.5, 20, 4, 17.5, 1.5, 12)
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3));
  }

  Path _eyeOff() {
    return Path()
      ..moveTo(3, 3)
      ..lineTo(21, 21)
      ..moveTo(7, 6.8)
      ..cubicTo(9.6, 4.9, 12, 4, 12, 4)
      ..cubicTo(15.5, 4, 20, 6.5, 22.5, 12)
      ..cubicTo(21.4, 14.3, 20, 16.6, 18, 18.4)
      ..moveTo(13.2, 19.4)
      ..cubicTo(12.8, 19.8, 12.4, 20, 12, 20)
      ..cubicTo(8.5, 20, 4, 17.5, 1.5, 12)
      ..cubicTo(2.8, 9.3, 4.6, 7.6, 7, 6.8);
  }

  Path _search() {
    return Path()
      ..addOval(Rect.fromCircle(center: const Offset(10.5, 10.5), radius: 6.3))
      ..moveTo(15.2, 15.2)
      ..lineTo(20.5, 20.5);
  }

  Path _tag() {
    return Path()
      ..moveTo(3, 4)
      ..lineTo(12, 4)
      ..lineTo(20, 12)
      ..lineTo(12, 20)
      ..lineTo(4, 12)
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(8.5, 8.5), radius: 1.5));
  }

  Path _lock() {
    return Path()
      ..moveTo(8, 10.5)
      ..lineTo(8, 8.5)
      ..arcToPoint(
        const Offset(16, 8.5),
        radius: const Radius.circular(4),
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(16, 10.5)
      ..moveTo(6, 10.5)
      ..lineTo(18, 10.5)
      ..lineTo(18, 18.5)
      ..arcToPoint(
        const Offset(17, 19.5),
        radius: const Radius.circular(1.5),
        largeArc: false,
        clockwise: false,
      )
      ..lineTo(7, 19.5)
      ..arcToPoint(
        const Offset(6, 18.5),
        radius: const Radius.circular(1.5),
        largeArc: false,
        clockwise: false,
      )
      ..close();
  }

  Path _info() {
    return Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 7.5))
      ..addOval(Rect.fromCircle(center: const Offset(12, 8.2), radius: 0.8))
      ..moveTo(12, 11)
      ..lineTo(12, 16.5);
  }

  Path _openInNew() {
    return Path()
      ..moveTo(5.5, 9.5)
      ..lineTo(5.5, 18.5)
      ..lineTo(14.5, 18.5)
      ..lineTo(14.5, 9.5)
      ..close()
      ..moveTo(9.5, 14.5)
      ..lineTo(18.5, 5.5)
      ..moveTo(18.5, 5.5)
      ..lineTo(13, 5.5)
      ..moveTo(18.5, 5.5)
      ..lineTo(18.5, 11);
  }

  Path _cancel() {
    return Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 7.5))
      ..moveTo(8.5, 8.5)
      ..lineTo(15.5, 15.5)
      ..moveTo(15.5, 8.5)
      ..lineTo(8.5, 15.5);
  }

  Path _list() {
    return Path()
      ..moveTo(6.5, 7.2)
      ..lineTo(8.5, 7.2)
      ..moveTo(11, 7.2)
      ..lineTo(18, 7.2)
      ..moveTo(6.5, 12.2)
      ..lineTo(8.5, 12.2)
      ..moveTo(11, 12.2)
      ..lineTo(18, 12.2)
      ..moveTo(6.5, 17.2)
      ..lineTo(8.5, 17.2)
      ..moveTo(11, 17.2)
      ..lineTo(18, 17.2);
  }

  Path _toggleOn() {
    return Path()
      ..moveTo(6.5, 7.5)
      ..lineTo(17.5, 7.5)
      ..arcToPoint(
        const Offset(22, 12),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..arcToPoint(
        const Offset(17.5, 16.5),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(6.5, 16.5)
      ..arcToPoint(
        const Offset(2, 12),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..arcToPoint(
        const Offset(6.5, 7.5),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(16.5, 12), radius: 3));
  }

  Path _toggleOff() {
    return Path()
      ..moveTo(6.5, 7.5)
      ..lineTo(17.5, 7.5)
      ..arcToPoint(
        const Offset(22, 12),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..arcToPoint(
        const Offset(17.5, 16.5),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(6.5, 16.5)
      ..arcToPoint(
        const Offset(2, 12),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..arcToPoint(
        const Offset(6.5, 7.5),
        radius: const Radius.circular(4.5),
        largeArc: false,
        clockwise: true,
      )
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(7.5, 12), radius: 3));
  }

  Path _send() {
    return Path()
      ..moveTo(3, 11.5)
      ..lineTo(21, 3.5)
      ..lineTo(16.5, 20)
      ..lineTo(12, 13.5)
      ..close()
      ..moveTo(3, 11.5)
      ..lineTo(12, 13.5)
      ..lineTo(21, 3.5);
  }

  Path _checkSeal() {
    return Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 7.5))
      ..moveTo(8.5, 12)
      ..lineTo(11, 14.5)
      ..lineTo(15.5, 9.5);
  }

  Path _calendarX() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 6, 16, 15),
          const Radius.circular(2.5),
        ),
      )
      ..moveTo(4, 10)
      ..lineTo(20, 10)
      ..moveTo(8.5, 3.5)
      ..lineTo(8.5, 7)
      ..moveTo(15.5, 3.5)
      ..lineTo(15.5, 7)
      ..moveTo(9.5, 12.5)
      ..lineTo(14.5, 17.5)
      ..moveTo(14.5, 12.5)
      ..lineTo(9.5, 17.5);
  }

  Path _chevronRight() {
    return Path()
      ..moveTo(9, 5.5)
      ..lineTo(15, 12)
      ..lineTo(9, 18.5);
  }

  /// VISUALIZAÇÃO PREMIUM — moldura de imagem com uma cena minimalista
  /// (sol + montanha), traço único na grade 24×24.
  Path _visualPreview() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 5, 17, 14),
          const Radius.circular(2),
        ),
      )
      ..addOval(Rect.fromCircle(center: const Offset(8.2, 9.2), radius: 1.4))
      ..moveTo(5.8, 16.6)
      ..lineTo(10.2, 11)
      ..lineTo(14.6, 16.6)
      ..close();
  }

  @override
  bool shouldRepaint(_AppIconPainter oldDelegate) {
    return oldDelegate.glyph != glyph || oldDelegate.color != color;
  }
}
