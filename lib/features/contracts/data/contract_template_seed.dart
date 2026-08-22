import 'package:eventpro/features/contracts/models/contract_template_category.dart';

/// Item declarativo do seed de MODELOS DE CONTRATO.
///
/// Os modelos REFERENCIAM as cláusulas profissionais já existentes na
/// biblioteca (por [clauseLibraryIds]) e definem apenas composição/ordem.
/// Nenhum texto jurídico é duplicado aqui.
class ContractTemplateSeedItem {
  const ContractTemplateSeedItem({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.sortOrder,
    required this.clauseLibraryIds,
    this.optionalClauseIds = const {},
  });

  final String id;
  final String name;
  final String description;
  final ContractTemplateCategory category;
  final int sortOrder;

  /// IDs das cláusulas da biblioteca, na ordem do modelo.
  final List<String> clauseLibraryIds;

  /// Cláusulas OPCIONAIS por padrão (ex.: USO DE IMAGEM).
  final Set<String> optionalClauseIds;
}

/// Modelos iniciais do EventPro (MODELOS PREMIUM).
///
/// A composição segue a sugestão oficial do PLAY e utiliza exclusivamente as
/// 16 cláusulas profissionais da biblioteca:
///
/// 01 Objeto · 02 Serviços Contratados · 03 Valor e Condições de Pagamento ·
/// 04 Prazo e Validade · 05 Montagem, Desmontagem e Operação ·
/// 06 Responsabilidades da Contratada · 07 Responsabilidades do Contratante ·
/// 08 Alterações no Evento · 09 Cancelamento e Rescisão ·
/// 10 Atrasos ou Inadimplência · 11 Danos aos Equipamentos ·
/// 12 Infraestrutura e Acesso ao Local · 13 Força Maior · 14 Uso de Imagem ·
/// 15 Disposições Gerais · 16 Foro.
abstract class ContractTemplateSeed {
  static const items = <ContractTemplateSeedItem>[
    ContractTemplateSeedItem(
      id: 'seed-template-geral',
      name: 'Prestação de Serviços — Geral',
      description:
          'Modelo padrão para prestação de serviços de eventos em geral.',
      category: ContractTemplateCategory.geral,
      sortOrder: 1,
      clauseLibraryIds: [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
        'seed-clause-04',
        'seed-clause-06',
        'seed-clause-07',
        'seed-clause-08',
        'seed-clause-09',
        'seed-clause-10',
        'seed-clause-11',
        'seed-clause-12',
        'seed-clause-13',
        'seed-clause-15',
        'seed-clause-16',
      ],
    ),
    ContractTemplateSeedItem(
      id: 'seed-template-casamento',
      name: 'Casamento',
      description: 'Modelo para cerimônias e festas de casamento.',
      category: ContractTemplateCategory.casamento,
      sortOrder: 2,
      optionalClauseIds: {'seed-clause-14'},
      clauseLibraryIds: [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
        'seed-clause-04',
        'seed-clause-05',
        'seed-clause-06',
        'seed-clause-07',
        'seed-clause-08',
        'seed-clause-09',
        'seed-clause-10',
        'seed-clause-11',
        'seed-clause-12',
        'seed-clause-14',
        'seed-clause-15',
        'seed-clause-16',
      ],
    ),
    ContractTemplateSeedItem(
      id: 'seed-template-quinze-anos',
      name: 'Aniversário / 15 Anos',
      description: 'Modelo para festas de aniversário e debutantes.',
      category: ContractTemplateCategory.quinzeAnos,
      sortOrder: 3,
      optionalClauseIds: {'seed-clause-14'},
      clauseLibraryIds: [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
        'seed-clause-04',
        'seed-clause-05',
        'seed-clause-06',
        'seed-clause-07',
        'seed-clause-08',
        'seed-clause-09',
        'seed-clause-10',
        'seed-clause-11',
        'seed-clause-12',
        'seed-clause-14',
        'seed-clause-15',
        'seed-clause-16',
      ],
    ),
    ContractTemplateSeedItem(
      id: 'seed-template-corporativo',
      name: 'Evento Corporativo',
      description: 'Modelo para eventos corporativos e empresariais.',
      category: ContractTemplateCategory.corporativo,
      sortOrder: 4,
      clauseLibraryIds: [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
        'seed-clause-04',
        'seed-clause-05',
        'seed-clause-06',
        'seed-clause-07',
        'seed-clause-12',
        'seed-clause-08',
        'seed-clause-09',
        'seed-clause-10',
        'seed-clause-11',
        'seed-clause-13',
        'seed-clause-15',
        'seed-clause-16',
      ],
    ),
    ContractTemplateSeedItem(
      id: 'seed-template-show',
      name: 'Show / Produção de Evento',
      description: 'Modelo para shows e produção de eventos.',
      category: ContractTemplateCategory.show,
      sortOrder: 5,
      clauseLibraryIds: [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
        'seed-clause-04',
        'seed-clause-05',
        'seed-clause-06',
        'seed-clause-07',
        'seed-clause-12',
        'seed-clause-11',
        'seed-clause-08',
        'seed-clause-09',
        'seed-clause-10',
        'seed-clause-13',
        'seed-clause-15',
        'seed-clause-16',
      ],
    ),
    ContractTemplateSeedItem(
      id: 'seed-template-formatura',
      name: 'Formatura',
      description: 'Modelo para formaturas e colações de grau.',
      category: ContractTemplateCategory.formatura,
      sortOrder: 6,
      optionalClauseIds: {'seed-clause-14'},
      clauseLibraryIds: [
        'seed-clause-01',
        'seed-clause-02',
        'seed-clause-03',
        'seed-clause-04',
        'seed-clause-05',
        'seed-clause-06',
        'seed-clause-07',
        'seed-clause-12',
        'seed-clause-08',
        'seed-clause-09',
        'seed-clause-10',
        'seed-clause-11',
        'seed-clause-14',
        'seed-clause-15',
        'seed-clause-16',
      ],
    ),
  ];
}
