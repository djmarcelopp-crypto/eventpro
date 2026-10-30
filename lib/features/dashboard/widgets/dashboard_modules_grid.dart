import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// GRID DOS MÓDULOS — bloco central da referência oficial
/// (`Dashboard OPPER PRO em modo escuro`).
///
/// Medidas lidas na prancha (897 px → 430 lógicos, fator 2,086):
/// * 3 colunas, margem 16, vão horizontal 12 e vertical 12;
/// * cartão de **125 × 128,5** — todos iguais;
/// * raio 18, filete neutro de 1 px, fundo #0A0A0A;
/// * tile do ícone 48 × 48 (glifo 26) com a cor do módulo, seta circular 26
///   (glifo 13) no canto superior direito;
/// * rótulo em CAIXA ALTA 13,5 com entreletra 0,8 e descrição 13 em até duas
///   linhas — a hierarquia tipográfica da prancha.
///
/// Nenhum dado é inventado: o cartão é apenas a porta do módulo real (`onTap`)
/// com um rótulo curto.
class DashboardModuleEntry {
  const DashboardModuleEntry({
    required this.label,
    required this.description,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String description;
  final IconData icon;

  /// Cor do ícone, medida na prancha. Não trocar.
  final Color color;
  final VoidCallback onTap;
}

class DashboardModulesGrid extends StatelessWidget {
  const DashboardModulesGrid({super.key, required this.modules});

  /// Módulos reais na ordem da prancha: Clientes | Catálogo | Orçamentos,
  /// depois Contratos | Agenda | Financeiro.
  final List<DashboardModuleEntry> modules;

  static const double _gap = 12;

  /// Altura do cartão na prancha `Painel premium de eventos OPPERPRO`:
  /// 151 px em 576 de largura → **112,7** lógicos.
  ///
  /// O cartão não tem mais bloco de descrição — só ícone e rótulo —, então a
  /// altura é fixa em qualquer escala do sistema: o rótulo é de uma linha e já
  /// se ajusta sozinho (`scaleDown`), sem esticar o cartão.
  static const double _height = 112.7;

  /// Respiro entre o tile do ícone e o rótulo. Na prancha o topo do rótulo
  /// fica a ~69% da altura do cartão; com o ícone de 48 e o padding de 12, o
  /// vão que reproduz essa posição é 14.
  static const double _iconLabelGap = 14;

  static double heightFor(BuildContext context) => _height;

  /// Estilo do rótulo, base da prancha: caixa alta 13,5 com entreletra 0,8.
  ///
  /// Fica em UM lugar só porque o tamanho é **um só para os seis cartões**:
  /// ver [_fittedLabelStyle]. Se cada cartão ajustasse o próprio texto por
  /// conta (o antigo `scaleDown` por cartão), "AGENDA" — o rótulo mais curto —
  /// ficaria no tamanho cheio enquanto "ORÇAMENTOS" e "FINANCEIRO" encolhiam,
  /// e a grade passaria a ter rótulos de tamanhos diferentes.
  static const TextStyle labelBaseStyle = TextStyle(
    fontFamily: 'Inter',
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.8,
    color: Color(0xFFF2F2F2),
  );

  /// Respiro horizontal interno do cartão: 16 à esquerda, 12 à direita.
  static const double labelInsetHorizontal = 28;

  /// Meio ponto de folga: o arredondamento do `letterSpacing` pode devolver um
  /// texto 1/100 de ponto mais largo que a conta; sem a folga, o rótulo
  /// encostaria na borda do cartão em telas estreitas.
  static const double labelSafety = 0.5;

  /// Entreletra mínima antes de encolher a fonte: em telas estreitas é melhor
  /// apertar o espaçamento (que continua leve, 0,2) do que reduzir o corpo —
  /// assim a grade de um iPhone 375 não vira letra miúda.
  static const double labelMinLetterSpacing = 0.2;

  /// Um ÚNICO estilo para todos os rótulos, ajustado na MESMA proporção.
  ///
  /// Ordem do ajuste, sempre no rótulo mais largo e sempre aplicado aos seis:
  ///   1. cabe na fonte cheia da prancha → usa a prancha;
  ///   2. cabe com a entreletra mínima → só aperta o espaçamento;
  ///   3. ainda não cabe → reduz corpo e entreletra pelo mesmo fator.
  ///
  /// Resultado: **mesmo tamanho, mesmo peso, mesmo alinhamento e mesma
  /// hierarquia** nos seis nomes — nenhum rótulo encolhe por conta própria,
  /// que é o que fazia "AGENDA" parecer maior que os outros.
  static TextStyle fittedLabelStyle(
    BuildContext context,
    Iterable<String> labels,
    double maxWidth,
  ) {
    final available = maxWidth - labelInsetHorizontal - labelSafety;
    if (available <= 0 || labels.isEmpty) return labelBaseStyle;

    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;

    double widestFor(TextStyle style) {
      var widest = 0.0;
      for (final label in labels) {
        final painter = TextPainter(
          text: TextSpan(text: label.toUpperCase(), style: style),
          textScaler: textScaler,
          maxLines: 1,
          textDirection: textDirection,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
      return widest;
    }

    final plateWidth = widestFor(labelBaseStyle);
    if (plateWidth <= available) return labelBaseStyle;

    final tightened = labelBaseStyle.copyWith(
      letterSpacing: labelMinLetterSpacing,
    );
    final tightenedWidth = widestFor(tightened);
    if (tightenedWidth <= available) return tightened;

    final ratio = available / tightenedWidth;
    return tightened.copyWith(
      fontSize: tightened.fontSize! * ratio,
      letterSpacing: labelMinLetterSpacing * ratio,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (modules.isEmpty) return const SizedBox.shrink();

    final rows = (modules.length / 3).ceil();
    final cardHeight = heightFor(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            (constraints.maxWidth - _gap * 2) / 3;
        final labelStyle = fittedLabelStyle(
          context,
          modules.map((module) => module.label),
          cardWidth,
        );

        return Column(
          key: const Key('dashboard_mobile_modules'),
          children: [
            for (var row = 0; row < rows; row++) ...[
              if (row > 0) const SizedBox(height: _gap),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var column = 0; column < 3; column++) ...[
                    if (column > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: row * 3 + column < modules.length
                          ? _ModuleCard(
                              data: modules[row * 3 + column],
                              height: cardHeight,
                              labelStyle: labelStyle,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.data,
    required this.height,
    required this.labelStyle,
  });

  final DashboardModuleEntry data;
  final double height;

  /// Estilo já normalizado para a grade inteira — todos os cartões recebem o
  /// MESMO objeto, então nenhum rótulo pode divergir de tamanho ou peso.
  final TextStyle labelStyle;

  static const double _radius = 18;
  static const double _iconBox = 48;
  static const double _arrowBox = 26;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(_radius);
    return SizedBox(
      height: height,
      child: Material(
        color: const Color(0xFF0A0A0A),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: data.onTap,
          borderRadius: radius,
          splashColor: data.color.withValues(alpha: 0.06),
          highlightColor: data.color.withValues(alpha: 0.04),
          child: CustomPaint(
            painter: const _CardEdgePainter(_radius),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tile do ícone: 48 × 48, cor do módulo em tom de
                      // detalhe — preenchimento e anel baixos, sem halo.
                      Container(
                        width: _iconBox,
                        height: _iconBox,
                        decoration: BoxDecoration(
                          color: data.color.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: data.color.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Center(
                          child: Icon(data.icon, size: 26, color: data.color),
                        ),
                      ),
                      const Spacer(),
                      // Seta circular: 26 de diâmetro, glifo 13. Contorno
                      // discreto — orienta, não ilumina.
                      Container(
                        width: _arrowBox,
                        height: _arrowBox,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.13),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_outward_rounded,
                          size: 13,
                          color: Colors.white.withValues(alpha: 0.46),
                        ),
                      ),
                    ],
                  ),
                  // Rótulo em caixa alta, entreletra aberta — a linguagem
                  // tipográfica da prancha. O estilo vem pronto do grid, então
                  // "CLIENTES", "CATÁLOGO", "ORÇAMENTOS", "CONTRATOS",
                  // "AGENDA" e "FINANCEIRO" têm exatamente o mesmo tamanho e o
                  // mesmo peso. `scaleDown` fica só como rede de segurança
                  // para escala de fonte extrema do sistema.
                  SizedBox(height: DashboardModulesGrid._iconLabelGap),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.label.toUpperCase(),
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.left,
                      style: labelStyle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filete do cartão — **cinza grafite**, não dourado.
///
/// O acabamento aprovado usa o filete neutro (amostrado em ~#38383A) para
/// desenhar o cartão; o dourado fica reservado à identidade (tile do ícone,
/// nome do usuário, ações curtas). O traço continua variando de cima para
/// baixo — é o que dá profundidade ao cartão —, mas sem acender a borda.
class _CardEdgePainter extends CustomPainter {
  const _CardEdgePainter(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.hairline,
          AppColors.hairlineDim,
          Color(0xFF333335),
        ],
        stops: [0, 0.55, 1],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CardEdgePainter oldDelegate) =>
      oldDelegate.radius != radius;
}
