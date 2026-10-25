import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/providers/company_profile_provider.dart';
import '../agendapro_tokens.dart';
import '../models/agenda_weather.dart';
import '../providers/agenda_weather_provider.dart';

/// Escolha do LOCAL da previsão — a Agenda nunca lê o clima de um lugar que o
/// usuário não autorizou.
///
/// Três caminhos, todos explícitos:
///   • localização do dispositivo (pede autorização ao sistema na hora);
///   • cidade da empresa (dado já cadastrado em Configurações);
///   • busca manual de cidade.
Future<void> showAgendaWeatherLocationDialog(
  BuildContext context,
  WidgetRef ref,
) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (_) => const _WeatherLocationDialog(),
  );
}

class _WeatherLocationDialog extends ConsumerStatefulWidget {
  const _WeatherLocationDialog();

  @override
  ConsumerState<_WeatherLocationDialog> createState() =>
      _WeatherLocationDialogState();
}

class _WeatherLocationDialogState
    extends ConsumerState<_WeatherLocationDialog> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  List<AgendaWeatherCity> _results = const [];
  bool _searching = false;
  bool _searched = false;
  String? _failureMessage;

  @override
  void initState() {
    super.initState();
    // Estado da autorização do sistema, só informativo (sem disparar diálogo).
    ref.read(deviceLocationServiceProvider).status().then((value) {
      if (!mounted) return;
      setState(() => _deviceStatus = value);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _deviceStatus = 'unknown';

  Future<void> _search() async {
    final term = _controller.text.trim();
    if (term.length < 2 || _searching) return;
    setState(() {
      _searching = true;
      _failureMessage = null;
    });
    try {
      final results = await ref
          .read(agendaWeatherLocationControllerProvider)
          .searchCities(term);
      if (!mounted) return;
      setState(() {
        _results = results;
        _searched = true;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _searched = true;
        _results = const [];
        _failureMessage = 'Não foi possível buscar agora. Verifique a conexão.';
      });
    }
  }

  Future<void> _select(AgendaWeatherCity city) async {
    await ref.read(agendaWeatherLocationControllerProvider).selectCity(city);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _useDevice() async {
    await ref
        .read(agendaWeatherLocationControllerProvider)
        .useDeviceLocation();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _useCompany() async {
    await ref.read(agendaWeatherLocationControllerProvider).useCompanyCity();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(companyProfileProvider);
    final companyCity = profile?.address.city?.trim();
    final companyState = profile?.address.state?.trim();
    final companyLabel = companyCity == null || companyCity.isEmpty
        ? 'Cidade não cadastrada'
        : [companyCity, companyState]
              .whereType<String>()
              .where((value) => value.isNotEmpty)
              .join(', ');

    return Dialog(
      backgroundColor: const Color(0xFF0B0B0C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
        side: BorderSide(
          color: AgendaProTokens.primaryAction.withValues(alpha: 0.28),
        ),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 15,
                    color: AgendaProTokens.primaryAction,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'LOCAL DA PREVISÃO',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2.6,
                        color: AgendaProTokens.primaryAction,
                      ),
                    ),
                  ),
                  InkWell(
                    key: const Key('agenda_weather_location_close'),
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(999),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: AgendaProTokens.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _Option(
                key: const Key('agenda_weather_use_device'),
                icon: Icons.near_me_outlined,
                title: 'Usar minha localização',
                subtitle: _deviceSubtitle(),
                onTap: _useDevice,
              ),
              const SizedBox(height: 8),
              _Option(
                key: const Key('agenda_weather_use_company'),
                icon: Icons.business_outlined,
                title: 'Cidade da empresa',
                subtitle: companyLabel,
                onTap: _useCompany,
              ),
              const SizedBox(height: 16),
              Text(
                'OU ESCOLHA UMA CIDADE',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.8,
                  color: AgendaProTokens.textMuted.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('agenda_weather_city_field'),
                      controller: _controller,
                      focusNode: _focusNode,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AgendaProTokens.textPrimary,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Cidade ou município',
                        hintStyle: TextStyle(
                          fontSize: 12.5,
                          color: AgendaProTokens.textMuted.withValues(
                            alpha: 0.8,
                          ),
                        ),
                        filled: true,
                        fillColor: const Color(0xFF141412),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: AgendaProTokens.border.withValues(alpha: 0.9),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: AgendaProTokens.border.withValues(alpha: 0.9),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: AgendaProTokens.primaryAction.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 36,
                    width: 36,
                    child: IconButton(
                      key: const Key('agenda_weather_city_search'),
                      onPressed: _searching ? null : _search,
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      tooltip: 'Buscar cidade',
                      style: IconButton.styleFrom(
                        backgroundColor: AgendaProTokens.primaryAction
                            .withValues(alpha: 0.14),
                        foregroundColor: AgendaProTokens.primaryAction,
                        disabledForegroundColor: AgendaProTokens.textMuted,
                      ),
                      icon: _searching
                          ? const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.4,
                                color: AgendaProTokens.primaryAction,
                              ),
                            )
                          : const Icon(Icons.search_rounded),
                    ),
                  ),
                ],
              ),
              if (_results.isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 210),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _results.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2),
                    itemBuilder: (context, index) {
                      final city = _results[index];
                      return InkWell(
                        key: Key('agenda_weather_city_${city.label}'),
                        onTap: () => _select(city),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  city.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AgendaProTokens.textPrimary,
                                  ),
                                ),
                              ),
                              if (city.country != null)
                                Text(
                                  city.country!,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AgendaProTokens.textMuted
                                        .withValues(alpha: 0.9),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              if (_searched && _results.isEmpty && !_searching) ...[
                const SizedBox(height: 10),
                Text(
                  _failureMessage ?? 'Nenhuma cidade encontrada.',
                  key: const Key('agenda_weather_city_empty'),
                  style: TextStyle(
                    fontSize: 11,
                    color: AgendaProTokens.textMuted.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _deviceSubtitle() {
    switch (_deviceStatus) {
      case 'authorized':
        return 'Autorizada · coordenada usada apenas para a previsão';
      case 'denied':
        return 'Permissão negada · ajuste em Ajustes do Sistema';
      case 'restricted':
        return 'Restringida pelo sistema';
      case 'notDetermined':
        return 'O sistema vai pedir autorização';
      case 'unsupported':
        return 'Indisponível nesta plataforma · escolha uma cidade';
      default:
        return 'Usa a localização autorizada pelo sistema';
    }
  }
}

class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: const Color(0xFF121210),
          border: Border.all(
            color: AgendaProTokens.primaryAction.withValues(alpha: 0.16),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: AgendaProTokens.primaryAction),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AgendaProTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.25,
                      color: AgendaProTokens.textMuted.withValues(alpha: 0.95),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: AgendaProTokens.textMuted.withValues(alpha: 0.8),
            ),
          ],
        ),
      ),
    );
  }
}
