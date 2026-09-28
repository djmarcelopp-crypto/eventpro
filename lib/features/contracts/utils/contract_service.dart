import 'package:eventpro/features/quotes/data/repositories/quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/contract_clause_library_repository.dart';
import '../data/repositories/contract_clause_repository.dart';
import '../data/repositories/contract_event_snapshot_repository.dart';
import '../data/repositories/contract_repository.dart';
import '../data/repositories/contract_template_repository.dart';
import '../models/contract.dart';
import '../models/contract_clause.dart';
import '../models/contract_operation_result.dart';
import '../models/contract_status.dart';
import '../models/contract_template.dart';
import 'contract_event_snapshot_freezer.dart';
import 'contract_recommended_clauses_resolver.dart';
import 'contract_validator.dart';
import 'contract_write_transaction.dart';

/// Contract write/read orchestration without workflow transition rules.
///
/// Status-transition eligibility lives exclusively in
/// [ContractWorkflowService]. Methods here validate existence/integrity,
/// preserve [Contract.createdAt], stamp [Contract.updatedAt] via the clock,
/// and persist through the repository.
///
/// A criação do contrato é ATÔMICA: contrato, fotografia do evento e cópia das
/// cláusulas acontecem na mesma transação, de modo que uma falha em qualquer
/// etapa não deixa um contrato parcialmente criado.
class ContractService {
  ContractService({
    required this._contractRepository,
    required this._templateRepository,
    required this._quoteRepository,
    required this._clauseRepository,
    required this._libraryRepository,
    required this._eventSnapshotRepository,
    required this._runInTransaction,
    ContractRecommendedClausesResolver? recommendedClausesResolver,
    ContractEventSnapshotFreezer? eventSnapshotFreezer,
    DateTime Function()? clock,
  }) : _recommendedClausesResolver =
           recommendedClausesResolver ??
           ContractRecommendedClausesResolver(
             templateRepository: _templateRepository,
             libraryRepository: _libraryRepository,
           ),
       _eventSnapshotFreezer =
           eventSnapshotFreezer ?? const ContractEventSnapshotFreezer(),
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final ContractRepository _contractRepository;
  final ContractTemplateRepository _templateRepository;
  final QuoteRepository _quoteRepository;
  final ContractClauseRepository _clauseRepository;
  final ContractClauseLibraryRepository _libraryRepository;
  final ContractEventSnapshotRepository _eventSnapshotRepository;
  final ContractRecommendedClausesResolver _recommendedClausesResolver;
  final ContractEventSnapshotFreezer _eventSnapshotFreezer;

  /// Delimita a transação de criação do contrato. Obrigatória e explícita em
  /// todos os pontos de construção: é o que garante que ninguém monte o serviço
  /// "sem transação" por descuido.
  final ContractWriteTransaction _runInTransaction;

  final DateTime Function() _clock;

  Future<ContractOperationResult> create({
    required String quoteId,
    String? templateId,
    String? contractNumber,
    String notes = '',
    DateTime? expiresAt,
  }) async {
    final quote = await _quoteRepository.findById(quoteId);
    if (quote == null) {
      return ContractOperationResult.quoteNotFound();
    }

    if (quote.status != QuoteStatus.approved) {
      return ContractOperationResult.quoteNotApproved();
    }

    final activeContracts = await _contractRepository.listByQuoteId(quoteId);
    if (activeContracts.any((c) => c.status.isActive)) {
      return ContractOperationResult.duplicateActiveContract();
    }

    ContractTemplate? template;
    if (templateId != null) {
      template = await _templateRepository.findById(templateId);
      if (template == null) {
        return ContractOperationResult.templateNotFound();
      }
      if (!template.active) {
        return ContractOperationResult.templateInactive();
      }
    }

    final number = (contractNumber ?? await _nextContractNumber()).trim();
    final fieldsResult = ContractValidator.validateFields(
      quoteId: quoteId,
      contractNumber: number,
      status: ContractStatus.draft,
    );
    if (!fieldsResult.isValid) {
      return ContractOperationResult.validationFailed(fieldsResult.errors);
    }

    if (await _hasDuplicateNumber(number)) {
      return ContractOperationResult.duplicateNumber();
    }

    final now = _clock();
    final contract = Contract(
      id: _uuid.v7(),
      quoteId: quoteId,
      templateId: templateId,
      contractNumber: number,
      status: ContractStatus.draft,
      expiresAt: expiresAt,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );

    // CONGELAMENTO + CÓPIA NA MESMA TRANSAÇÃO DO CONTRATO.
    //
    // Contrato, fotografia do evento e cláusulas formam uma unidade: se
    // qualquer etapa falhar, o rollback desfaz tudo e nenhum contrato
    // parcialmente criado sobra no banco.
    try {
      return await _runInTransaction(() async {
        await _contractRepository.insert(contract);
        await _eventSnapshotRepository.insert(
          _eventSnapshotFreezer.freeze(
            contractId: contract.id,
            event: quote.eventSnapshot,
            frozenAt: now,
          ),
        );
        await _copyApplicableClauses(contract, template, quote, now);
        return ContractOperationResult.success(contract);
      });
    } catch (_) {
      return ContractOperationResult.failure();
    }
  }

  /// CÓPIA AUTOMÁTICA SEM DUPLICAÇÃO (regra obrigatória).
  ///
  /// Copia cláusulas somente se o contrato ainda não possuir nenhuma; nunca
  /// duplica cláusulas já persistidas. Com `templateId` a composição do modelo
  /// é respeitada; sem modelo, usa o [ContractRecommendedClausesResolver].
  /// Depois da criação, o contrato é a única fonte de verdade.
  Future<void> _copyApplicableClauses(
    Contract contract,
    ContractTemplate? template,
    Quote quote,
    DateTime now,
  ) async {
    final existing = await _clauseRepository.listByContractId(contract.id);
    if (existing.isNotEmpty) return;

    if (template != null) {
      await _copyTemplateClauses(contract, template, now);
      return;
    }

    final recommended = await _recommendedClausesResolver.resolve(
      contract: contract,
      quote: quote,
    );
    await _copyRecommendedClauses(contract, recommended, now);
  }

  /// COPIAS as cláusulas resolvidas como recomendadas para o contrato.
  ///
  /// Cópia independente com `sourceLibraryId` rastreando a origem; nunca há
  /// vínculo mutável com a biblioteca ou o modelo.
  Future<void> _copyRecommendedClauses(
    Contract contract,
    List<RecommendedClauseSource> sources,
    DateTime now,
  ) async {
    var position = 1;
    for (final source in sources) {
      await _clauseRepository.insert(
        ContractClause(
          id: _uuid.v7(),
          contractId: contract.id,
          sourceLibraryId: source.libraryId,
          position: position++,
          title: source.title,
          content: source.content,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  /// COPIAS as cláusulas do modelo para o contrato recém-criado.
  ///
  /// Regra fundamental do MODELOS PREMIUM: nunca há vínculo mutável. Cada
  /// cláusula da biblioteca é COPIADA para o contrato com `sourceLibraryId`
  /// rastreando a origem — alterar o modelo ou a biblioteca depois não altera
  /// contratos já gerados, e editar a cláusula do contrato não altera o
  /// modelo nem a biblioteca.
  Future<void> _copyTemplateClauses(
    Contract contract,
    ContractTemplate template,
    DateTime now,
  ) async {
    if (template.clauses.isEmpty) return;
    final library = await _libraryRepository.listAll();
    final byId = {for (final item in library) item.id: item};

    for (final templateClause in template.clauses) {
      final item = byId[templateClause.libraryClauseId];
      if (item == null) continue;
      await _clauseRepository.insert(
        ContractClause(
          id: _uuid.v7(),
          contractId: contract.id,
          sourceLibraryId: item.id,
          position: templateClause.position,
          title: item.title.trim(),
          content: item.content.trim(),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  Future<ContractOperationResult> updateNotes({
    required String id,
    required String notes,
  }) async {
    final existing = await _contractRepository.findById(id);
    if (existing == null) {
      return ContractOperationResult.notFound();
    }

    final now = _clock();
    final updated = existing.copyWith(
      notes: notes.trim(),
      createdAt: existing.createdAt,
      updatedAt: now,
    );

    try {
      await _contractRepository.update(updated);
      return ContractOperationResult.success(updated);
    } catch (_) {
      return ContractOperationResult.failure();
    }
  }

  /// Persists `generated` status and [Contract.generatedAt].
  ///
  /// Caller must already validate the transition via [ContractWorkflowService].
  Future<ContractOperationResult> applyGenerated(String id) {
    return _persist(
      id: id,
      apply: (existing, now) => existing.copyWith(
        status: ContractStatus.generated,
        generatedAt: now,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  /// Persists `sent` status and [Contract.sentAt].
  ///
  /// Caller must already validate the transition via [ContractWorkflowService].
  Future<ContractOperationResult> applySent(String id) {
    return _persist(
      id: id,
      apply: (existing, now) => existing.copyWith(
        status: ContractStatus.sent,
        sentAt: now,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  /// Persists `signed` status and [Contract.signedAt].
  ///
  /// Caller must already validate the transition via [ContractWorkflowService].
  Future<ContractOperationResult> applySigned(String id) {
    return _persist(
      id: id,
      apply: (existing, now) => existing.copyWith(
        status: ContractStatus.signed,
        signedAt: now,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  /// Persists `cancelled` status.
  ///
  /// Caller must already validate the transition via [ContractWorkflowService].
  Future<ContractOperationResult> applyCancelled(String id) {
    return _persist(
      id: id,
      apply: (existing, now) => existing.copyWith(
        status: ContractStatus.cancelled,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  /// Persists `expired` status.
  ///
  /// Caller must already validate the transition via [ContractWorkflowService].
  Future<ContractOperationResult> applyExpired(String id) {
    return _persist(
      id: id,
      apply: (existing, now) => existing.copyWith(
        status: ContractStatus.expired,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  /// Exclui um contrato descartável seguindo a política oficial de exclusão.
  ///
  /// Regra:
  /// - PODE excluir: `draft`, `generated`, `cancelled`;
  /// - NÃO PODE excluir: `sent`;
  /// - NUNCA pode excluir: `signed`;
  /// - NÃO pode excluir nesta fase: `expired`.
  ///
  /// A exclusão respeita o FK `ON DELETE CASCADE` da tabela
  /// `contract_clauses` (cláusulas vinculadas são removidas junto).
  Future<ContractOperationResult> delete(String id) async {
    final existing = await _contractRepository.findById(id);
    if (existing == null) {
      return ContractOperationResult.notFound();
    }

    switch (existing.status) {
      case ContractStatus.sent:
        return ContractOperationResult.cannotDeleteSent();
      case ContractStatus.signed:
        return ContractOperationResult.cannotDeleteSigned();
      case ContractStatus.expired:
        return ContractOperationResult.cannotDeleteExpired();
      case ContractStatus.draft:
      case ContractStatus.generated:
      case ContractStatus.cancelled:
        break;
    }

    try {
      await _contractRepository.delete(id);
      return ContractOperationResult.deleted();
    } catch (_) {
      return ContractOperationResult.failure();
    }
  }

  Future<Contract?> findById(String id) => _contractRepository.findById(id);

  Future<List<Contract>> listByQuoteId(String quoteId) =>
      _contractRepository.listByQuoteId(quoteId);

  /// Persiste o caminho do arquivo PDF gerado em [Contract.filePath].
  ///
  /// Preserva os demais campos e stampa [Contract.updatedAt]. Não altera o
  /// status: apenas registra o documento salvo (regeneração sempre substitui
  /// o caminho pelo arquivo mais recente).
  Future<ContractOperationResult> applyFilePath({
    required String id,
    required String filePath,
  }) {
    return _persist(
      id: id,
      apply: (existing, now) => existing.copyWith(
        filePath: filePath,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  Future<ContractOperationResult> _persist({
    required String id,
    required Contract Function(Contract existing, DateTime now) apply,
  }) async {
    final existing = await _contractRepository.findById(id);
    if (existing == null) {
      return ContractOperationResult.notFound();
    }

    final now = _clock();
    final updated = apply(existing, now);

    try {
      await _contractRepository.update(updated);
      return ContractOperationResult.success(updated);
    } catch (_) {
      return ContractOperationResult.failure();
    }
  }

  Future<String> _nextContractNumber() async {
    final now = _clock();
    final year = now.year;
    final prefix = 'CTR-$year-';
    final all = await _contractRepository.listAll();
    var maxSequence = 0;
    for (final contract in all) {
      final number = contract.contractNumber;
      if (!number.startsWith(prefix)) continue;
      final suffix = number.substring(prefix.length);
      final sequence = int.tryParse(suffix);
      if (sequence != null && sequence > maxSequence) {
        maxSequence = sequence;
      }
    }
    final next = (maxSequence + 1).toString().padLeft(4, '0');
    return '$prefix$next';
  }

  Future<bool> _hasDuplicateNumber(String number, {String? excludingId}) async {
    final all = await _contractRepository.listAll();
    final needle = number.toLowerCase();
    return all.any(
      (contract) =>
          contract.id != excludingId &&
          contract.contractNumber.trim().toLowerCase() == needle,
    );
  }
}
