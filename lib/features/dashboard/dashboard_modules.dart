import '../../core/theme/app_icons.dart';

enum DashboardModuleId {
  clients,
  catalog,
  quotes,
  contracts,
  agenda,
  financial,
  equipment,
  team,
  operations,
  logistics,
  visualPreview,
  settings,
}

class DashboardModule {
  const DashboardModule({
    required this.id,
    required this.title,
    required this.description,
    required this.glyph,
  });

  final DashboardModuleId id;
  final String title;
  final String description;
  final AppIconGlyph glyph;
}

const List<DashboardModule> dashboardModules = [
  DashboardModule(
    id: DashboardModuleId.clients,
    title: 'Clientes',
    description: 'Gerencie clientes e contatos',
    glyph: AppIconGlyph.clients,
  ),
  DashboardModule(
    id: DashboardModuleId.catalog,
    title: 'Catálogo',
    description: 'Serviços e equipamentos',
    glyph: AppIconGlyph.catalog,
  ),
  DashboardModule(
    id: DashboardModuleId.quotes,
    title: 'Orçamentos',
    description: 'Crie e envie orçamentos',
    glyph: AppIconGlyph.quotes,
  ),
  DashboardModule(
    id: DashboardModuleId.contracts,
    title: 'Contratos',
    description: 'Modelos e assinaturas',
    glyph: AppIconGlyph.contracts,
  ),
  DashboardModule(
    id: DashboardModuleId.agenda,
    title: 'Agenda',
    description: 'Propostas, eventos confirmados e bloqueios',
    glyph: AppIconGlyph.agenda,
  ),
  DashboardModule(
    id: DashboardModuleId.financial,
    title: 'Financeiro',
    description: 'Receitas, despesas e saldo',
    glyph: AppIconGlyph.financial,
  ),
  DashboardModule(
    id: DashboardModuleId.equipment,
    title: 'Estoque',
    description: 'Equipamentos e inventário',
    glyph: AppIconGlyph.equipment,
  ),
  DashboardModule(
    id: DashboardModuleId.team,
    title: 'Equipe',
    description: 'Colaboradores e funções',
    glyph: AppIconGlyph.team,
  ),
  DashboardModule(
    id: DashboardModuleId.operations,
    title: 'Operações',
    description: 'Operações dos eventos',
    glyph: AppIconGlyph.checkSeal,
  ),
  DashboardModule(
    id: DashboardModuleId.logistics,
    title: 'Logística',
    description: 'Veículos e transporte',
    glyph: AppIconGlyph.logistics,
  ),
  DashboardModule(
    id: DashboardModuleId.visualPreview,
    title: 'Visualização',
    description: 'Render premium do evento',
    glyph: AppIconGlyph.visualPreview,
  ),
  DashboardModule(
    id: DashboardModuleId.settings,
    title: 'Configurações',
    description: 'Dados da empresa',
    glyph: AppIconGlyph.settings,
  ),
];
