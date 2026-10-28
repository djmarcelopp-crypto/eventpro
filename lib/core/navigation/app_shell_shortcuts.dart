import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/router/app_router.dart';
import 'app_shell_destination.dart';

/// Atalhos personalizáveis da barra inferior.
///
/// A Visão Geral NÃO tem bloco de "Acesso rápido": os quatro atalhos vivem na
/// navegação inferior, sempre visíveis. A tela inicial é fixa — o usuário nunca
/// consegue se trancar fora da Home.
///
/// Vagas: **quatro** atalhos + "Visão Geral". A Home não entra na escolha; as
/// demais rotas do shell, sim (nenhum destino foi inventado: a validação usa
/// [appShellDestinations]).
const int appShellShortcutSlots = 4;

/// Rota fixa da barra (nunca removível, nunca reordenável).
const String appShellHomeRoute = AppRoutes.dashboard;

/// Atalhos padrão: os quatro módulos de uso diário da prancha.
const List<String> defaultAppShellShortcutRoutes = [
  AppRoutes.agenda,
  AppRoutes.clients,
  AppRoutes.quotes,
  AppRoutes.financial,
];

/// Rotas oferecidas no editor — todas as do shell, menos a Home.
List<AppShellDestination> get appShellShortcutCandidates => [
  for (final destination in appShellDestinations)
    if (destination.route != appShellHomeRoute) destination,
];

/// A rota pode ocupar uma vaga? Só destinos reais do shell, exceto a Home.
bool isAppShellShortcutRoute(String route) {
  if (route == appShellHomeRoute) return false;
  return appShellDestinations.any((destination) => destination.route == route);
}

/// Quatro rotas válidas, sem repetição — ou o padrão.
///
/// Tolerante por princípio: um arquivo antigo/corrompido não pode quebrar a
/// navegação. Qualquer coisa fora da regra cai no padrão.
List<String> normalizeAppShellShortcuts(Iterable<String> routes) {
  final parsed = <String>[];
  for (final route in routes) {
    if (!isAppShellShortcutRoute(route)) continue;
    if (parsed.contains(route)) continue;
    parsed.add(route);
  }
  if (parsed.length != appShellShortcutSlots) {
    return List.of(defaultAppShellShortcutRoutes);
  }
  return parsed;
}

/// Preferência persistida dos atalhos da barra.
class AppShellShortcutsPreference {
  const AppShellShortcutsPreference(this.routes);

  final List<String> routes;

  Map<String, Object?> toJson() => {'routes': routes};

  static AppShellShortcutsPreference fromJson(Map<String, Object?> json) {
    final raw = json['routes'];
    if (raw is! List) {
      return const AppShellShortcutsPreference(
        defaultAppShellShortcutRoutes,
      );
    }
    return AppShellShortcutsPreference(
      normalizeAppShellShortcuts(raw.whereType<String>()),
    );
  }
}

/// Persistência em ARQUIVO PRÓPRIO, fora do banco.
///
/// Atalho é preferência de interface, não dado de negócio: nenhuma migração de
/// schema, e o banco do aparelho continua intocado. Mesmo princípio já usado
/// pelo local do clima.
class AppShellShortcutsStore {
  AppShellShortcutsStore({this.fileName = 'app_shell_shortcuts.json'});

  final String fileName;

  /// Fallback em memória: sem diretório disponível (teste, simulador), a sessão
  /// continua funcionando sem persistir.
  AppShellShortcutsPreference? _memory;

  /// Ambiente de teste (`flutter test`) não tem diretório de aplicação: o canal
  /// do path_provider fica sem resposta. Tentar resolver ali deixa um timer de
  /// timeout pendente — que falha o teardown de QUALQUER teste de widget, não
  /// só os desta preferência. Por isso o disco só é tocado no app de verdade.
  static bool get _canPersist =>
      !Platform.environment.containsKey('FLUTTER_TEST');

  Future<List<File>> _candidates() async {
    if (!_canPersist) return const [];
    // Limite de tempo: se o canal de plataforma não responder (plugin
    // indisponível), a escrita falha e o app segue funcionando — nunca fica
    // preso em "salvando".
    final base = await getApplicationSupportDirectory().timeout(
      const Duration(seconds: 2),
    );
    return [
      File('${base.path}/eventpro/$fileName'),
      File('${base.path}/$fileName'),
    ];
  }

  Future<AppShellShortcutsPreference> read() async {
    if (_memory != null) return _memory!;
    try {
      for (final file in await _candidates()) {
        if (!await file.exists()) continue;
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is! Map) continue;
        return AppShellShortcutsPreference.fromJson(
          decoded.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
    } catch (error) {
      debugPrint('[app-shell-shortcuts] falha ao ler atalhos: $error');
    }
    return const AppShellShortcutsPreference(defaultAppShellShortcutRoutes);
  }

  Future<void> write(AppShellShortcutsPreference preference) async {
    _memory = preference;
    try {
      final json = jsonEncode(preference.toJson());
      for (final file in await _candidates()) {
        try {
          await file.parent.create(recursive: true);
          await file.writeAsString(json, flush: true);
          return;
        } catch (error) {
          debugPrint(
            '[app-shell-shortcuts] falha ao persistir em ${file.path}: $error',
          );
        }
      }
    } catch (error) {
      debugPrint('[app-shell-shortcuts] falha ao resolver diretório: $error');
    }
  }
}

/// Armazenamento dos atalhos da barra (arquivo próprio, fora do banco).
final appShellShortcutsStoreProvider = Provider<AppShellShortcutsStore>(
  (ref) => AppShellShortcutsStore(),
);

/// Atalhos ativos na barra — sempre quatro rotas válidas e na ordem escolhida.
///
/// Enquanto o arquivo é lido, a barra usa o padrão: nenhum item pisca nem some.
class AppShellShortcutsController extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final preference = await ref.watch(appShellShortcutsStoreProvider).read();
    return List.unmodifiable(preference.routes);
  }

  /// Grava a nova seleção. A regra de quatro vagas é validada aqui: qualquer
  /// lista fora disso é recusada em vez de deixar a barra sem atalhos.
  Future<bool> save(List<String> routes) async {
    if (routes.length != appShellShortcutSlots) return false;
    if (routes.toSet().length != appShellShortcutSlots) return false;
    if (!routes.every(isAppShellShortcutRoute)) return false;

    await ref
        .read(appShellShortcutsStoreProvider)
        .write(AppShellShortcutsPreference(List.of(routes)));
    state = AsyncData(List.unmodifiable(routes));
    return true;
  }

  /// Volta à ordem padrão da prancha.
  Future<void> reset() => save(List.of(defaultAppShellShortcutRoutes));
}

final appShellShortcutsProvider =
    AsyncNotifierProvider<AppShellShortcutsController, List<String>>(
      AppShellShortcutsController.new,
    );

/// Rotas da barra na ordem final: Home fixa + os quatro atalhos escolhidos.
List<String> appShellBarRoutes(List<String>? shortcuts) => [
  appShellHomeRoute,
  ...(shortcuts ?? defaultAppShellShortcutRoutes),
];
