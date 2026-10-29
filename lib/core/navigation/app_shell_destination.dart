import '../../app/router/app_router.dart';
import '../theme/app_icons.dart';

/// Top-level shell destinations shared by rail and drawer.
class AppShellDestination {
  const AppShellDestination({
    required this.label,
    required this.glyph,
    required this.route,
    required this.matchPrefixes,
  });

  final String label;
  final AppIconGlyph glyph;
  final String route;
  final List<String> matchPrefixes;
}

const List<AppShellDestination> appShellDestinations = [
  AppShellDestination(
    // O nome canônico da tela em todo o produto (docs, gaveta, editor de
    // atalhos) é "Visão Geral" — a barra inferior da prancha é ilustrativa e
    // usar "Início" só aqui criaria inconsistência de nomenclatura.
    label: 'Visão Geral',
    glyph: AppIconGlyph.operations,
    route: AppRoutes.dashboard,
    matchPrefixes: [AppRoutes.dashboard],
  ),
  AppShellDestination(
    label: 'DJ PRO AI',
    glyph: AppIconGlyph.djPro,
    route: AppRoutes.assistant,
    matchPrefixes: [AppRoutes.assistant],
  ),
  AppShellDestination(
    label: 'WhatsApp',
    glyph: AppIconGlyph.whatsapp,
    route: AppRoutes.whatsapp,
    matchPrefixes: [AppRoutes.whatsapp],
  ),
  AppShellDestination(
    label: 'Visualização',
    glyph: AppIconGlyph.visualPreview,
    route: AppRoutes.visualPreview,
    matchPrefixes: [AppRoutes.visualPreview],
  ),
  AppShellDestination(
    label: 'Clientes',
    glyph: AppIconGlyph.clients,
    route: AppRoutes.clients,
    matchPrefixes: [AppRoutes.clients],
  ),
  AppShellDestination(
    label: 'Catálogo',
    glyph: AppIconGlyph.catalog,
    route: AppRoutes.catalog,
    matchPrefixes: [AppRoutes.catalog],
  ),
  AppShellDestination(
    label: 'Orçamentos',
    glyph: AppIconGlyph.quotes,
    route: AppRoutes.quotes,
    matchPrefixes: [AppRoutes.quotes],
  ),
  AppShellDestination(
    label: 'Contratos',
    glyph: AppIconGlyph.contracts,
    route: AppRoutes.contracts,
    matchPrefixes: [AppRoutes.contracts],
  ),
  AppShellDestination(
    label: 'Agenda',
    glyph: AppIconGlyph.agenda,
    route: AppRoutes.agenda,
    matchPrefixes: [AppRoutes.agenda],
  ),
  AppShellDestination(
    label: 'Financeiro',
    glyph: AppIconGlyph.financial,
    route: AppRoutes.financial,
    matchPrefixes: [AppRoutes.financial],
  ),
  AppShellDestination(
    label: 'Estoque',
    glyph: AppIconGlyph.equipment,
    route: AppRoutes.equipment,
    matchPrefixes: [AppRoutes.equipment],
  ),
  AppShellDestination(
    label: 'Equipe',
    glyph: AppIconGlyph.team,
    route: AppRoutes.team,
    matchPrefixes: [AppRoutes.team],
  ),
  AppShellDestination(
    label: 'Operações',
    glyph: AppIconGlyph.checkSeal,
    route: AppRoutes.operationsLots,
    matchPrefixes: [AppRoutes.operationsLots],
  ),
  AppShellDestination(
    label: 'Logística',
    glyph: AppIconGlyph.logistics,
    route: AppRoutes.vehicles,
    matchPrefixes: [AppRoutes.vehicles],
  ),
  AppShellDestination(
    label: 'Configurações',
    glyph: AppIconGlyph.settings,
    route: AppRoutes.settings,
    matchPrefixes: [AppRoutes.settings],
  ),
];

int appShellSelectedIndex(String location) {
  for (var index = 0; index < appShellDestinations.length; index++) {
    final destination = appShellDestinations[index];
    for (final prefix in destination.matchPrefixes) {
      if (location == prefix || location.startsWith('$prefix/')) {
        return index;
      }
    }
  }
  return 0;
}

/// Rotas "full-bleed": dispensam o menu lateral para dar ÁREA HORIZONTAL à
/// composição aprovada.
///
/// - Agenda: MASTER REFERENCE (Agenda do Dia + Calendário/Próximos Eventos/DJ
///   PRO AI) respira melhor ocupando a largura inteira.
///
/// A Visão Geral NÃO é full-bleed: o menu lateral permanece exatamente como no
/// OPPER PRO original (mesma navegação, dimensões e comportamento). A ausência
/// do menu na referência visual serviu apenas para isolar o conteúdo central.
///
/// Restrito a estas rotas: as demais telas mantêm o menu exatamente como antes.
const List<String> appShellFullBleedPrefixes = [AppRoutes.agenda];

/// True quando a rota atual deve ocupar a largura total, sem o menu lateral.
bool appShellUsesFullBleed(String location) {
  for (final prefix in appShellFullBleedPrefixes) {
    if (location == prefix || location.startsWith('$prefix/')) {
      return true;
    }
  }
  return false;
}
