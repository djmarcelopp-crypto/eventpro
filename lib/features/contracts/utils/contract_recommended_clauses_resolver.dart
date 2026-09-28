import 'package:eventpro/features/quotes/models/quote.dart';

import '../data/repositories/contract_clause_library_repository.dart';
import '../data/repositories/contract_template_repository.dart';
import '../models/contract.dart';
import '../models/contract_clause_applicability.dart';
import '../models/contract_clause_library_item.dart';
import '../models/contract_template.dart';
import '../models/contract_template_category.dart';
import '../models/contract_template_clause.dart';

/// Cláusula recomendada pronta para cópia em um contrato.
///
/// Carrega somente a origem ([libraryId]) e o texto resolvido; a persistência
/// como [ContractClause] é responsabilidade de quem a aplica.
class RecommendedClauseSource {
  const RecommendedClauseSource({
    required this.libraryId,
    required this.title,
    required this.content,
  });

  final String libraryId;
  final String title;
  final String content;
}

/// Resolve as cláusulas recomendadas para um contrato sem cláusulas.
///
/// Regra (fonte única de recomendação):
/// 1. Quando o contrato possui `templateId`: respeita EXATAMENTE a composição
///    do modelo (ordem das cláusulas referenciadas).
/// 2. Sem modelo: mapeia o tipo de evento do orçamento para a categoria e:
///    - se existe modelo ATIVO da categoria, usa a composição dele;
///    - senão, usa as cláusulas ATIVAS da biblioteca "Todos" + da categoria,
///      na ordem da biblioteca.
///
/// Nunca consulta a biblioteca na geração do PDF — apenas na criação do
/// contrato ou na ação "Adicionar cláusulas recomendadas".
class ContractRecommendedClausesResolver {
  ContractRecommendedClausesResolver({
    required ContractTemplateRepository templateRepository,
    required ContractClauseLibraryRepository libraryRepository,
  }) : _templateRepository = templateRepository,
       _libraryRepository = libraryRepository;

  final ContractTemplateRepository _templateRepository;
  final ContractClauseLibraryRepository _libraryRepository;

  /// Resolve a lista ordenada de cláusulas recomendadas para [contract].
  Future<List<RecommendedClauseSource>> resolve({
    required Contract contract,
    required Quote quote,
  }) async {
    final library = await _libraryRepository.listAll();
    final byId = {for (final item in library) item.id: item};

    // 1. Modelo explícito do contrato: composição é a fonte de verdade.
    final templateId = contract.templateId;
    if (templateId != null) {
      final template = await _templateRepository.findById(templateId);
      if (template != null && template.clauses.isNotEmpty) {
        return _resolveTemplate(template.clauses, byId);
      }
    }

    // 2. Sem modelo: categoria derivada do tipo de evento do orçamento.
    final category = categoryForEventType(quote.eventSnapshot.type);
    final categoryTemplate = await _activeTemplateForCategory(category);
    if (categoryTemplate != null && categoryTemplate.clauses.isNotEmpty) {
      return _resolveTemplate(categoryTemplate.clauses, byId);
    }

    return _resolveLibraryFallback(category, byId);
  }

  /// Mapeia o tipo de evento (texto livre do orçamento) para a categoria.
  ///
  /// Não reconhecido → [ContractTemplateCategory.geral] (fallback da
  /// biblioteca "Todos").
  static ContractTemplateCategory categoryForEventType(String? type) {
    final value = type?.trim().toLowerCase() ?? '';
    if (value.isEmpty) return ContractTemplateCategory.geral;
    if (value.contains('casamento') ||
        value.contains('wedding') ||
        value.contains('noiv')) {
      return ContractTemplateCategory.casamento;
    }
    if (value.contains('15') ||
        value.contains('debut') ||
        value.contains('quinze')) {
      return ContractTemplateCategory.quinzeAnos;
    }
    if (value.contains('corporativ') ||
        value.contains('empresarial') ||
        value.contains('congresso') ||
        value.contains('convenção') ||
        value.contains('convencao')) {
      return ContractTemplateCategory.corporativo;
    }
    if (value.contains('show') ||
        value.contains('música') ||
        value.contains('musica') ||
        value.contains('concerto') ||
        value.contains('festa')) {
      return ContractTemplateCategory.show;
    }
    if (value.contains('formatura') ||
        value.contains('colação') ||
        value.contains('colacao') ||
        value.contains('colac')) {
      return ContractTemplateCategory.formatura;
    }
    return ContractTemplateCategory.geral;
  }

  Future<ContractTemplate?> _activeTemplateForCategory(
    ContractTemplateCategory category,
  ) async {
    if (category == ContractTemplateCategory.geral ||
        category == ContractTemplateCategory.outro) {
      return null;
    }
    final templates = await _templateRepository.listAll();
    final match =
        templates
            .where((template) => template.active)
            .where((template) => template.category == category)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return match.isEmpty ? null : match.first;
  }

  /// Converte a composição de um modelo em fontes ordenadas (respeitando a
  /// ordem definida no modelo). Referências ausentes na biblioteca são
  /// ignoradas — o seed nunca quebra.
  List<RecommendedClauseSource> _resolveTemplate(
    List<ContractTemplateClause> templateClauses,
    Map<String, ContractClauseLibraryItem> byId,
  ) {
    final ordered = List<ContractTemplateClause>.from(templateClauses)
      ..sort((a, b) => a.position.compareTo(b.position));
    final sources = <RecommendedClauseSource>[];
    for (final templateClause in ordered) {
      final item = byId[templateClause.libraryClauseId];
      if (item == null) continue;
      sources.add(
        RecommendedClauseSource(
          libraryId: item.id,
          title: item.title.trim(),
          content: item.content.trim(),
        ),
      );
    }
    return sources;
  }

  /// Fallback: cláusulas ATIVAS da biblioteca "Todos" + da categoria.
  List<RecommendedClauseSource> _resolveLibraryFallback(
    ContractTemplateCategory category,
    Map<String, ContractClauseLibraryItem> byId,
  ) {
    final applicability = _applicabilityFor(category);
    final items = byId.values.where((item) {
      if (!item.active) return false;
      if (applicability == null)
        return item.applicability == ContractClauseApplicability.todos;
      return item.applicability == ContractClauseApplicability.todos ||
          item.applicability == applicability;
    }).toList()..sort((a, b) => a.position.compareTo(b.position));

    return [
      for (final item in items)
        RecommendedClauseSource(
          libraryId: item.id,
          title: item.title.trim(),
          content: item.content.trim(),
        ),
    ];
  }

  /// Categoria → aplicabilidade correspondente da biblioteca. Categorias sem
  /// especificidade (geral/outro) retornam `null` → apenas "Todos".
  ContractClauseApplicability? _applicabilityFor(
    ContractTemplateCategory category,
  ) {
    return switch (category) {
      ContractTemplateCategory.casamento =>
        ContractClauseApplicability.casamento,
      ContractTemplateCategory.quinzeAnos =>
        ContractClauseApplicability.quinzeAnos,
      ContractTemplateCategory.corporativo =>
        ContractClauseApplicability.corporativo,
      ContractTemplateCategory.show => ContractClauseApplicability.show,
      ContractTemplateCategory.formatura =>
        ContractClauseApplicability.formatura,
      ContractTemplateCategory.geral || ContractTemplateCategory.outro => null,
    };
  }
}
