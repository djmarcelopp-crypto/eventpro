import 'package:flutter/material.dart';

import '../../../core/widgets/event_pro_back_button.dart';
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

  /// Largura da marca (tinta de 203px medida na referência).
  static const double brandWidth = 205.0;

  /// Vão entre a marca e as abas (x305→x387).
  static const double brandToTabsGap = 82.0;

  /// Vão entre as abas e a busca (x831→x915).
  static const double tabsToSearchGap = 84.0;

  /// Largura da busca (x915→x1250).
  static const double searchWidth = 335.0;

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
        // O miolo (abas + busca) absorve a folga da faixa. As abas cedem
        // PRIMEIRO — e só quando o conjunto realmente não cabe — para que a
        // ação e a conta permaneçam ancoradas à direita em qualquer largura.
        Expanded(
          child: Row(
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
              const SizedBox(width: tabsToSearchGap),
              SizedBox(
                width: searchWidth,
                child: AgendaSearchField(
                  clock: clock,
                  fallbackDay: today,
                  answerOffset: const Offset(0, (height - 46) / 2 + 8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 22),
        _newEventButton(),
        const SizedBox(width: 20),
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
        if (shouldShowBack) ...[
          EventProBackButton(onBack: onBack),
          const SizedBox(width: 31),
        ],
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
                              fontSize: 21,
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
                              fontSize: 21,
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
          height: controlHeight,
          constraints: const BoxConstraints(minWidth: actionWidth),
          padding: const EdgeInsets.symmetric(horizontal: 17),
          decoration: BoxDecoration(
            color: AgendaProTokens.primaryAction,
            borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
          ),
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
                'Novo evento',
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
