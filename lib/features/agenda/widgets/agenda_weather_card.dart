import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_weather.dart';
import '../providers/agenda_weather_provider.dart';
import 'agenda_weather_location_dialog.dart';

/// Cartão de previsão do tempo da coluna de contexto.
///
/// ANATOMIA MEDIDA NO MOCKUP APROVADO (`Mockup da Agenda OPPER PRO`,
/// 1586×992 — cartão em x24→477, y467→752, 285px de altura):
///
///   • faixa 1 — SELO CIRCULAR do tempo (50px) à esquerda e, ao lado, o dia
///     por extenso ("Quarta, 21 de outubro") com o local logo abaixo;
///   • faixa 2 — temperatura ATUAL grande (dígitos de 34px) à esquerda e, ao
///     lado, a condição do céu com máxima/mínima abaixo;
///   • faixa 3 — previsão horária em 8 colunas (00h, 03h… 21h), cada uma com
///     hora, ícone e temperatura;
///   • faixa 4 — chance de chuva, vento e índice UV.
///
/// As proporções são as do original: o selo e a temperatura ocupam a metade
/// esquerda; condição, máxima/mínima e o restante da leitura vivem à direita.
///
/// Honestidade de dados: o cartão NUNCA fabrica leitura. Sem fonte de clima
/// ele mantém a MESMA moldura (selo + data + local) e declara a
/// indisponibilidade — a Agenda não apresenta número inventado como se fosse
/// observação real.
class AgendaWeatherCard extends ConsumerWidget {
  const AgendaWeatherCard({super.key, this.clock, this.height});

  /// Relógio injetável (mesma convenção dos demais componentes da Agenda).
  final DateTime Function()? clock;

  /// Altura do cartão na composição wide. Quando informada, o corpo distribui
  /// as faixas na área disponível; sem ela o cartão usa a altura natural
  /// (composição empilhada/harness isolado).
  final double? height;

  /// Altura da leitura COMPLETA (selo + temperatura + faixa horária +
  /// indicadores) — a faixa da referência, 285px arredondada para a grade.
  static const double readingHeight = 288.0;

  /// Altura do estado INDISPONÍVEL em composição empilhada — mesma ESTRUTURA
  /// e mesma faixa do cartão com leitura; o que muda é o conteúdo.
  static const double compactHeight = 288.0;

  /// Faixa que o cartão ocupa na coluna wide, MEDIDA na referência aprovada:
  /// 288px de 833px de coluna = 34,6%. Vale para os DOIS estados — com e sem
  /// leitura — porque a composição da referência não muda de altura.
  static double bandHeight(double columnHeight) =>
      (columnHeight * 0.346).clamp(210.0, 312.0);

  /// Altura reservada por quem não informa a faixa (composição empilhada).
  static double heightFor({required bool hasReading}) =>
      hasReading ? readingHeight : compactHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(agendaWeatherProvider);
    final now = (clock ?? DateTime.now)();
    final result = weather.value;
    final snapshot = result?.snapshot;
    final failure = result?.failure ?? AgendaWeatherFailure.unknown;
    final loading = weather.isLoading && !weather.hasValue;

    final card = Container(
      key: const Key('agenda_weather_card'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      decoration: BoxDecoration(
        // Folha da agenda: mesma superfície do painel do dia, sem moldura
        // pesada — o cartão é uma seção da página, não um módulo de console.
        color: _paperColor,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
        border: Border.all(
          color: AgendaProTokens.primaryAction.withValues(alpha: 0.16),
        ),
      ),
      child: _Frame(
        now: now,
        locationLabel: snapshot?.locationLabel ?? result?.place?.label,
        badge: _WeatherBadge(
          condition: snapshot?.condition ?? AgendaWeatherCondition.unknown,
          available: snapshot != null,
        ),
        onChooseLocation: () =>
            showAgendaWeatherLocationDialog(context, ref),
        body: loading
            ? const _LoadingBody()
            : snapshot == null
            ? _UnavailableBody(
                failure: failure,
                onChooseLocation: () =>
                    showAgendaWeatherLocationDialog(context, ref),
                onRetry: () =>
                    ref.read(agendaWeatherLocationControllerProvider).refresh(),
              )
            : _ReadingBody(snapshot: snapshot),
      ),
    );

    if (height == null) return card;
    return SizedBox(height: height, child: card);
  }
}

const Color _paperColor = Color(0xFF0A0A0A);

/// SELO do tempo — o disco que abre o cartão na referência.
///
/// Na referência é um círculo de aro fino com o SOL dourado atrás de uma
/// NUVEM clara (tempo parcialmente nublado). O mesmo disco é usado em todas as
/// condições: muda só o glifo, nunca a moldura.
class _WeatherBadge extends StatelessWidget {
  const _WeatherBadge({
    required this.condition,
    this.available = true,
    this.size = 50,
  });

  final AgendaWeatherCondition condition;
  final bool available;
  final double size;

  @override
  Widget build(BuildContext context) {
    final partly =
        available && condition == AgendaWeatherCondition.partlyCloudy;
    final gold = AgendaProTokens.primaryAction;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x0FFFFFFF),
        border: Border.all(color: const Color(0x2BFFFFFF), width: 1),
      ),
      child: partly
          ? Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: size * 0.13,
                  right: size * 0.15,
                  child: Icon(
                    Icons.wb_sunny_rounded,
                    size: size * 0.48,
                    color: gold.withValues(alpha: 0.92),
                  ),
                ),
                Positioned(
                  bottom: size * 0.16,
                  left: size * 0.11,
                  child: Icon(
                    Icons.cloud_rounded,
                    size: size * 0.46,
                    color: const Color(0xFFD7D4CD),
                  ),
                ),
              ],
            )
          : Icon(
              available ? _iconFor(condition) : Icons.cloud_off_outlined,
              size: size * 0.5,
              color: available
                  ? gold.withValues(alpha: 0.86)
                  : AgendaProTokens.textMuted.withValues(alpha: 0.7),
            ),
    );
  }
}

/// Moldura do cartão: SOLO + LOCAL (com o selo) e, abaixo, o corpo da leitura.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.now,
    required this.body,
    required this.badge,
    this.locationLabel,
    this.onChooseLocation,
  });

  final DateTime now;
  final String? locationLabel;
  final VoidCallback? onChooseLocation;
  final Widget badge;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Altura finita (coluna da referência): as faixas se distribuem na
        // área disponível. Altura infinita (página empilhada): altura natural.
        final bounded = constraints.hasBoundedHeight;

        final header = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            badge,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _longDate(now),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AgendaProTokens.typoStatusBar.copyWith(
                      color: AgendaProTokens.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Semantics(
                    button: onChooseLocation != null,
                    label: 'Escolher o local da previsão',
                    child: InkWell(
                      key: const Key('agenda_weather_location_button'),
                      onTap: onChooseLocation,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 10,
                              color: AgendaProTokens.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                locationLabel ?? 'Escolher local',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AgendaProTokens.typoStatusBar.copyWith(
                                  color: AgendaProTokens.textMuted,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 12,
                              color: AgendaProTokens.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        if (!bounded) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [header, const SizedBox(height: 14), body],
          );
        }

        // A moldura fixa ocupa o selo (50) e o vão até a próxima faixa; o
        // corpo recebe o resto e distribui a leitura.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 14),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}

/// Leitura real disponível.
class _ReadingBody extends StatelessWidget {
  const _ReadingBody({required this.snapshot});

  final AgendaWeatherSnapshot snapshot;

  /// Alturas MEDIDAS na referência (cartão de 285px):
  ///   temperatura 34px de dígito, faixa horária 67px, indicadores 26px.
  static const double _mainRowHeight = 42.0;
  static const double _hourStripHeight = 68.0;
  static const double _statsHeight = 32.0;

  /// Mínimo para a faixa horária entrar inteira (temperatura + horas + UV).
  static const double _withStripHeight = _mainRowHeight + _hourStripHeight + _statsHeight + 18;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // A faixa horária só entra quando há altura para ela inteira — nunca
        // é cortada nem empurra os indicadores para fora do cartão.
        final showHours = snapshot.hours.isNotEmpty &&
            (!constraints.hasBoundedHeight ||
                constraints.maxHeight >= _withStripHeight);
        final bounded = constraints.hasBoundedHeight;

        final main = SizedBox(
          height: _mainRowHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '${snapshot.temperatureC}°',
                key: const Key('agenda_weather_temperature'),
                style: const TextStyle(
                  fontSize: 44,
                  height: 0.92,
                  fontWeight: FontWeight.w300,
                  color: AgendaProTokens.textPrimary,
                  letterSpacing: -1.2,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snapshot.condition.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AgendaProTokens.typoBody.copyWith(
                        color: AgendaProTokens.textPrimary,
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Máx ${snapshot.maxC}°   Min ${snapshot.minC}°',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        color: AgendaProTokens.textMuted,
                        fontSize: 10,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        if (!bounded) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              main,
              const SizedBox(height: 16),
              _hourStrip(snapshot.hours),
              const SizedBox(height: 16),
              _stats(snapshot),
            ],
          );
        }

        // A sobra é dividida IGUALMENTE entre as faixas: é o respiro da
        // referência, não um vão no rodapé.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            main,
            const Spacer(),
            if (showHours) _hourStrip(snapshot.hours),
            if (showHours) const Spacer(flex: 1),
            _stats(snapshot),
          ],
        );
      },
    );
  }

  Widget _hourStrip(List<AgendaWeatherHour> hours) {
    final shown = hours.take(8).toList(growable: false);
    // SEM faixa de fundo e SEM réguas: a referência não desenha uma tabela de
    // horas — desenha a leitura corrida, apenas com o dado.
    return SizedBox(
      height: _hourStripHeight,
      child: Row(
        children: [
          for (final hour in shown)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    hour.label,
                    maxLines: 1,
                    style: AgendaProTokens.typoStatusBar.copyWith(
                      color: AgendaProTokens.textMuted,
                      fontSize: 9,
                      height: 1.0,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Icon(
                    _iconFor(_conditionForHour(hour.hour)),
                    size: 19,
                    color: AgendaProTokens.textSecondary,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${hour.temperatureC}°',
                    maxLines: 1,
                    style: AgendaProTokens.typoBody.copyWith(
                      color: AgendaProTokens.textPrimary,
                      fontSize: 12,
                      height: 1.0,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _stats(AgendaWeatherSnapshot snapshot) {
    return SizedBox(
      height: _statsHeight,
      child: Row(
        children: [
          Expanded(
            child: _Stat(
              icon: Icons.water_drop_outlined,
              value: '${snapshot.rainChancePercent}%',
              label: 'Chance de chuva',
            ),
          ),
          Expanded(
            child: _Stat(
              icon: Icons.air,
              value: '${snapshot.windSpeedKmh} km/h',
              label: 'Vento ${snapshot.windDirection}'.trim(),
            ),
          ),
          Expanded(
            child: _Stat(
              icon: Icons.wb_sunny_outlined,
              value: '${snapshot.uvIndex}',
              label: 'Índice UV',
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 11, color: AgendaProTokens.textMuted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AgendaProTokens.typoBody.copyWith(
                  color: AgendaProTokens.textPrimary,
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AgendaProTokens.typoStatusBar.copyWith(
            color: AgendaProTokens.textMuted,
            fontSize: 9,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

/// Estado honesto: a Agenda não tem leitura de clima e diz POR QUÊ.
///
/// A composição é a MESMA do cartão com leitura (selo, data, local e as
/// faixas de conteúdo) para preservar a proporção da referência — mas cada
/// valor é um PLACEHOLDER NEUTRO ("—"). Nenhum número é fabricado.
class _UnavailableBody extends StatelessWidget {
  const _UnavailableBody({
    required this.failure,
    this.onChooseLocation,
    this.onRetry,
  });

  final AgendaWeatherFailure failure;
  final VoidCallback? onChooseLocation;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (failure) {
      AgendaWeatherFailure.permissionDenied => (
        'Clima indisponível',
        'Permissão de localização não concedida',
      ),
      AgendaWeatherFailure.locationUnavailable => (
        'Clima indisponível',
        'Localização do sistema indisponível',
      ),
      AgendaWeatherFailure.network => (
        'Clima indisponível',
        'Sem conexão com o serviço de previsão',
      ),
      AgendaWeatherFailure.serviceUnavailable => (
        'Clima indisponível',
        'A fonte de previsão não respondeu',
      ),
      AgendaWeatherFailure.noLocation => (
        'Clima indisponível',
        'Escolha uma cidade para ver a previsão',
      ),
      _ => ('Clima indisponível', 'Sem fonte de previsão configurada'),
    };

    return Column(
      key: const Key('agenda_weather_unavailable'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              '--°',
              style: TextStyle(
                fontSize: 44,
                height: 0.92,
                fontWeight: FontWeight.w300,
                color: Color(0x8A9A9186),
                letterSpacing: -1.2,
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AgendaProTokens.typoBody.copyWith(
                      color: AgendaProTokens.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    key: const Key('agenda_weather_unavailable_reason'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AgendaProTokens.typoStatusBar.copyWith(
                      color: AgendaProTokens.textMuted,
                      fontSize: 10,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // DUAS AÇÕES DISCRETAS — em coluna estreita os dois rótulos não cabem
        // lado a lado (era o que estourava a linha no estado "indisponível").
        // Wrap preserva a leitura da referência — texto + glifo, sem pílula —
        // e quebra para a linha de baixo em vez de cortar qualquer ação.
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _QuietAction(
              key: const Key('agenda_weather_choose_city'),
              icon: Icons.place_outlined,
              label: 'Escolher cidade',
              onTap: onChooseLocation,
            ),
            _QuietAction(
              key: const Key('agenda_weather_retry'),
              icon: Icons.refresh_rounded,
              label: 'Tentar novamente',
              onTap: onRetry,
            ),
          ],
        ),
      ],
    );
  }
}

/// Ação discreta do cartão: texto + glifo, sem pílula — a referência não tem
/// botões dentro do clima.
class _QuietAction extends StatelessWidget {
  const _QuietAction({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 11,
              color: AgendaProTokens.primaryAction.withValues(
                alpha: onTap == null ? 0.4 : 0.8,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: AgendaProTokens.primaryAction.withValues(
                  alpha: onTap == null ? 0.4 : 0.9,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carregando a primeira leitura: uma linha, sem números provisórios.
class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('agenda_weather_loading'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 1.4,
            color: AgendaProTokens.primaryAction,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Lendo a previsão…',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AgendaProTokens.typoBody.copyWith(
              color: AgendaProTokens.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

IconData _iconFor(AgendaWeatherCondition condition) {
  switch (condition) {
    case AgendaWeatherCondition.clear:
      return Icons.wb_sunny_outlined;
    case AgendaWeatherCondition.partlyCloudy:
      return Icons.cloud_queue;
    case AgendaWeatherCondition.cloudy:
      return Icons.cloud_outlined;
    case AgendaWeatherCondition.rain:
      return Icons.water_drop_outlined;
    case AgendaWeatherCondition.storm:
      return Icons.thunderstorm_outlined;
    case AgendaWeatherCondition.snow:
      return Icons.ac_unit_rounded;
    case AgendaWeatherCondition.fog:
      return Icons.foggy;
    case AgendaWeatherCondition.unknown:
      return Icons.help_outline;
  }
}

/// Categorização APENAS para escolher o glifo de uma hora cujo detalhe não veio
/// na leitura: madrugada/noite tendem a céu limpo, tarde a parcialmente nublado.
/// Não é dado meteorológico — é escolha de ícone para uma hora sem condição
/// própria informada.
AgendaWeatherCondition _conditionForHour(int hour) {
  if (hour >= 6 && hour < 18) return AgendaWeatherCondition.partlyCloudy;
  return AgendaWeatherCondition.clear;
}

String _longDate(DateTime date) {
  const weekDays = [
    'Segunda-feira',
    'Terça-feira',
    'Quarta-feira',
    'Quinta-feira',
    'Sexta-feira',
    'Sábado',
    'Domingo',
  ];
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
  return '${weekDays[date.weekday - 1]}, ${date.day} de '
      '${months[date.month - 1]}';
}
