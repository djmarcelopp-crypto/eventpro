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

/// Descrições dos módulos do Painel.
///
/// Regra: o título JÁ nomeia a função, então a descrição não repete o nome do
/// módulo — ela complementa (o que se faz lá dentro). Textos curtos, de no
/// máximo três palavras, para caberem nos cartões em até duas linhas e sem
/// reticências, inclusive com a fonte do sistema ampliada.
const List<DashboardModule> dashboardModules = [
  DashboardModule(
    id: DashboardModuleId.clients,
    title: 'Clientes',
    description: 'Cadastro e relacionamento',
    glyph: AppIconGlyph.clients,
  ),
  DashboardModule(
    id: DashboardModuleId.catalog,
    title: 'Catálogo',
    description: 'Equipamentos e serviços',
    glyph: AppIconGlyph.catalog,
  ),
  DashboardModule(
    id: DashboardModuleId.quotes,
    title: 'Orçamentos',
    description: 'Crie e envie propostas',
    glyph: AppIconGlyph.quotes,
  ),
  DashboardModule(
    id: DashboardModuleId.contracts,
    title: 'Contratos',
    description: 'Documentos e assinaturas',
    glyph: AppIconGlyph.contracts,
  ),
  DashboardModule(
    id: DashboardModuleId.agenda,
    title: 'Agenda',
    description: 'Eventos e programação',
    glyph: AppIconGlyph.agenda,
  ),
  DashboardModule(
    id: DashboardModuleId.financial,
    title: 'Financeiro',
    description: 'Controle financeiro',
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
