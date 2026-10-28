import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import 'agenda_search_field.dart';
import 'agenda_view_mode_toggle.dart';

/// BARRA SUPERIOR DA AGENDA — referência aprovada
/// (`Mockup da Agenda OPPER PRO`, 1586×992).
///
/// A faixa é medida na referência, não interpretada. Na largura de projeto
/// (1586) as âncoras de tinta são:
///
///   • MARCA — wordmark em x95 (203px de largura) + assinatura
///     "INTELIGÊNCIA PARA EVENTOS" logo abaixo (x92, 205px);
///   • ABAS — o grupo começa em x387 (a pílula ativa tem 107×52) e termina
///     em x830: Dia | Semana | Mês | Lista;
///   • BUSCA — campo de 335×52 em x915;
///   • AÇÃO — "+ Novo evento" em x1272 (145×52), a única peça dourada;
///   • CONTA — avatar de 48px encostado na margem direita.
///
/// O seletor de escopo (OPERAÇÃO/LIFE + REAL/MASTER) NÃO pertence a esta
/// faixa: ele não existe na referência e é o que espremia a busca. Ele vive no
/// cabeçalho da vista (folha do dia, semana, mês e lista), onde há espaço.
class AgendaTopBar extends StatelessWidget {
  const AgendaTopBar({
    super.key,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.onNewEvent,
    required this.onBack,
    required this.shouldShowBack,
    this.today,
    this.clock,
    this.operatorInitials,
    this.onProfile,
  });

  final AgendaViewMode viewMode;
  final ValueChanged<AgendaViewMode> onViewModeChanged;
  final VoidCallback onNewEvent;
  final VoidCallback onBack;
  final bool shouldShowBack;

  /// Dia em foco — âncora das perguntas sem data feitas na busca.
  final DateTime? today;

  /// Relógio injetável da tela — a busca usa o MESMO relógio da Agenda, sem o
  /// qual frases relativas seriam respondidas contra a data real da máquina.
  final DateTime Function()? clock;

  /// Iniciais do operador no avatar. Nulo esconde as iniciais (ícone neutro).
  final String? operatorInitials;

  /// Ação do botão de PERFIL — o avatar abre a empresa/perfil já existente.
  final VoidCallback? onProfile;

  /// Altura da faixa: na referência os elementos de 52px são centrados entre
  /// y26 e y78 — a faixa ocupa 76px a partir do topo do conteúdo (y14).
  static const double height = 76.0;

  /// Altura dos controles da faixa (abas, busca e ação).
  static const double controlHeight = 52.0;

  /// EMBLEMA oficial à esquerda — na referência ocupa x32→x79 (47×56) e é
  /// ele que ancora a marca na margem do conteúdo. O chevron de retorno da
  /// versão anterior não existe nesta faixa: a Agenda é destino-raiz.
  static const double emblemWidth = 48.0;
  static const double emblemHeight = 56.0;
  static const double emblemToWordmarkGap = 16.0;

  /// Largura do wordmark (tinta 95→294 na referência).
  static const double brandWidth = 199.0;

  /// Vão entre a marca e as abas (x295→x386).
  static const double brandToTabsGap = 91.0;

  /// Vão entre as abas e a busca (x831→x915) — usado na recomposição estreita.
  static const double tabsToSearchGap = 84.0;

  /// Largura da pílula de busca BUSCAR (x1268→x1421 na referência).
  static const double searchWidth = 150.0;

  /// Vão entre a data por extenso e a pílula de busca.
  static const double dateToSearchGap = 20.0;

  /// Largura do CTA (x1272→x1417).
  static const double actionWidth = 145.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Uma única faixa só quando a largura de projeto cabe inteira. Abaixo
        // disto a barra recompõe em duas linhas (nada é escondido).
        final singleLine = constraints.maxWidth >= 1450;
        if (singleLine) {
          return SizedBox(height: height, child: _singleLine());
        }
        return _stacked();
      },
    );
  }

  Widget _singleLine() {
    return Row(
      children: [
        _brand(),
        const SizedBox(width: brandToTabsGap),
        // Abas de vista: ocupam o miolo e ficam ancoradas à ESQUERDA dele
        // (referência: x386→x794). O `FittedBox` só reduz quando a faixa é
        // menor que o conteúdo — nunca no layout de projeto.
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AgendaViewModeToggle(
                value: viewMode,
                onChanged: onViewModeChanged,
              ),
            ),
          ),
        ),
        // DATA por extenso (referência: x926→x1168, antes da busca).
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: _dateLabel(),
          ),
        ),
        const SizedBox(width: dateToSearchGap),
        // BUSCA — pílula compacta "BUSCAR" (x1268→x1421).
        SizedBox(
          width: searchWidth,
          child: AgendaSearchField(
            clock: clock,
            fallbackDay: today,
            compact: true,
            answerOffset: const Offset(0, (height - 46) / 2 + 8),
          ),
        ),
        const SizedBox(width: 16),
        _newEventButton(),
        const SizedBox(width: 16),
        _avatar(),
      ],
    );
  }

  Widget _stacked() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // A marca cede (escala) quando a faixa estreita fica curta demais
            // para wordmark + ação + conta: nada é cortado.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: _brand(),
              ),
            ),
            const Spacer(),
            _newEventButton(),
            const SizedBox(width: 10),
            _avatar(),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AgendaViewModeToggle(
                  value: viewMode,
                  onChanged: onViewModeChanged,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AgendaSearchField(clock: clock, fallbackDay: today),
            ),
          ],
        ),
      ],
    );
  }

  /// Marca oficial: lockup TIPOGRÁFICO limpo + assinatura institucional.
  ///
  /// A referência de tipografia aprovada substitui o letreiro metálico por uma
  /// assinatura legível e silenciosa: "OPPER" em branco/prata e "PRO" em
  /// dourado, com a frase institucional logo abaixo. O arquivo oficial
  /// (`assets/branding/opper_pro/opper_pro_wordmark.png`) permanece no projeto
  /// como referência da marca — aqui só muda a APRESENTAÇÃO na Agenda.
  Widget _brand() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // EMBLEMA da marca (referência: 47×56 em x32). Substitui o chevron de
        // retorno que a versão anterior colocava nesta âncora.
        Image.asset(
          'assets/branding/opper_pro/opper_pro_emblem.png',
          key: const Key('agenda_brand_emblem'),
          width: emblemWidth,
          height: emblemHeight,
          fit: BoxFit.contain,
        ),
        const SizedBox(width: emblemToWordmarkGap),
        SizedBox(
          width: brandWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: 'OPPER PRO — Inteligência para Eventos',
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'OPPER',
                            style: TextStyle(
                              fontSize: 27,
                              height: 1.0,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 3.6,
                              // Branco levemente frio: a leitura de prata
                              // vem do contraste com o PRO dourado, não de um
                              // degradê que sujaria o texto.
                              color: const Color(0xFFF2F1EE),
                            ),
                          ),
                          TextSpan(
                            text: ' PRO',
                            style: TextStyle(
                              fontSize: 27,
                              height: 1.0,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 3.6,
                              color: AgendaProTokens.primaryAction,
                            ),
                          ),
                        ],
                      ),
                      key: const Key('agenda_brand_wordmark'),
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Assinatura SEMPRE em uma linha: em coluna estreita ela reduz
              // de corpo (FittedBox) em vez de quebrar em duas linhas.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'INTELIGÊNCIA PARA EVENTOS',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 8.5,
                    height: 1.1,
                    fontWeight: FontWeight.w500,
                    color: AgendaProTokens.textMuted.withValues(alpha: 0.92),
                    letterSpacing: 2.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Ação "+ Novo evento" — pílula dourada da referência (145×52).
  Widget _newEventButton() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('agenda_new_commitment_button'),
        onTap: onNewEvent,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
        child: Container(
          width: actionWidth,
          height: controlHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AgendaProTokens.primaryAction,
            borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.add_rounded,
                  size: 19,
                  color: AgendaProTokens.textOnGold,
                ),
                const SizedBox(width: 6),
                Text(
                  'Novo Evento',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: AgendaProTokens.textOnGold,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// DATA por extenso da referência (`Mockup da Agenda OPPER PRO`, x926→x1168):
  /// "26 de outubro de 2026". É a mesma data em foco na Agenda — não é um
  /// relógio independente nem um título.
  Widget _dateLabel() {
    const months = [
      'janeiro',
      'fevereiro',
      'março',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro',
    ];
    final base = today ?? DateTime.now();
    return Text(
      '${base.day} de ${months[base.month - 1]} de ${base.year}',
      key: const Key('agenda_header_date'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13,
        height: 1.2,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.2,
        color: AgendaProTokens.textSecondary,
      ),
    );
  }

  Widget _avatar() {
    final initials = operatorInitials;
    final onProfile = this.onProfile;
    final hasInitials = initials != null && initials.isNotEmpty;
    final face = Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF101010),
        border: Border.all(
          color: AgendaProTokens.primaryAction.withValues(alpha: 0.5),
        ),
      ),
      child: hasInitials
          ? Text(
              initials,
              style: TextStyle(
                fontSize: 14,
                height: 1.0,
                fontWeight: FontWeight.w600,
                color: AgendaProTokens.primaryAction,
                letterSpacing: 0.4,
              ),
            )
          // Sem perfil carregado não há iniciais: o círculo fica neutro e
          // NUNCA vira enfeite — ou é botão de perfil, ou não é desenhado.
          : Icon(
              Icons.settings_outlined,
              size: 21,
              color: AgendaProTokens.textSecondary,
            ),
    );

    if (onProfile == null) {
      return KeyedSubtree(
        key: const Key('agenda_operator_avatar'),
        child: face,
      );
    }

    return Tooltip(
      message: 'Perfil da empresa',
      child: Semantics(
        button: true,
        label: 'Abrir perfil da empresa',
        child: Material(
          key: const Key('agenda_operator_avatar'),
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('agenda_operator_profile_button'),
            customBorder: const CircleBorder(),
            onTap: onProfile,
            hoverColor: AgendaProTokens.primaryAction.withValues(alpha: 0.08),
            child: face,
          ),
        ),
      ),
    );
  }
}
