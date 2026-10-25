/// FASE 3 — real write surface of the Quotes module for the Agent Core.
///
/// One operation (`create_quote`), delegating to the **existing** quote stack:
/// creation reuses [QuoteDraftCreationService] (the very same service the
/// "Novo orçamento" screen and the AI-006 adapter use) and the issuer snapshot
/// is frozen through [AssistantQuoteCompanySnapshotPort] — the same capture the
/// screen performs. Nothing is re-implemented and no second persistence path
/// exists.
///
/// The invariants this port enforces are the ones the whole phase is about:
///
/// 1. **Draft only.** The quote is always persisted as [QuoteStatus.draft]. No
///    approval, sending or billing ever happens here.
/// 2. **Frozen payload.** The issuer snapshot is captured *before* persisting,
///    so a PDF-eligible draft is never born blocked — and a blocked draft is
///    never silently created.
/// 3. **Verified success.** Success is reported only after WRITE → READ-BACK →
///    VALIDATE. A write that could not be confirmed back is reported as an
///    unverified mutation, never as success.
/// 4. **No invented data.** With no company profile configured the draft is
///    created without an issuer and the caller is told the PDF stays blocked.
library;

import '../../assistant/domain/agent_core/agent_core.dart';
import '../../../core/formatting/brazilian_date_format.dart';
import '../../catalog/models/catalog_item.dart';
import '../../clients/models/client.dart';
import '../models/quote.dart';
import '../models/quote_client_snapshot.dart';
import '../models/quote_client_type.dart';
import '../models/quote_event_snapshot.dart';
import '../models/quote_line_item.dart';
import '../models/quote_package_component_snapshot.dart';
import '../models/quote_status.dart';
import '../utils/quote_calculator.dart';
import '../utils/quote_clone_note.dart';
import '../utils/quote_draft_creation_service.dart';
import '../utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'quote_assistant_company_snapshot_port.dart';
import 'quote_proposal_identity.dart';

/// Owning module — must match the catalogue's module name for routing.
const String _quotesModule = 'quote';
String? _text(Map<String, Object?> params, String key) {
  final value = params[key];
  if (value == null) return null;
  final trimmed = value.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}

int _intOr(Object? raw, int fallback) {
  if (raw == null) return fallback;
  if (raw is int) return raw;
  if (raw is num) return raw.round();
  final parsed = num.tryParse(raw.toString().replaceAll(',', '.'));
  return parsed == null ? fallback : parsed.round();
}

double _doubleOr(Object? raw, double fallback) {
  if (raw == null) return fallback;
  if (raw is num) return raw.toDouble();
  final parsed = num.tryParse(raw.toString().replaceAll(',', '.'));
  return parsed == null ? fallback : parsed.toDouble();
}

String _money(int cents) {
  final sign = cents < 0 ? '-' : '';
  final value = (cents.abs() / 100).toStringAsFixed(2).replaceAll('.', ',');
  return '${sign}R\$ $value';
}

/// Names of the items whose `unitPriceCents` was **not provided at all**.
///
/// An absent price and an explicit `0` are different things and must not be
/// conflated. The port used to read both as zero (`_intOr(map['unitPriceCents'],
/// 0)`), so a model that could not read the prices of the source quote produced
/// a draft whose every line was free — `ORC-2026-0013` and `ORC-2026-0014` were
/// persisted with 8 correct items and `total_cents = 0`, and the verified
/// read-back reported success. Missing data is now a slot the caller has to
/// fill; `0` stays legal because a courtesy item is a decision, not a loss.
List<String> _itemsMissingPrice(Map<String, Object?> parameters) {
  bool provided(Object? raw) =>
      raw != null && raw.toString().trim().isNotEmpty;

  final raw = parameters['items'];
  if (raw is List) {
    final missing = <String>[];
    for (var index = 0; index < raw.length; index++) {
      final entry = raw[index];
      if (entry is! Map) continue;
      final map = entry.cast<String, Object?>();
      if (!provided(map['unitPriceCents'])) {
        missing.add(_text(map, 'name') ?? 'item ${index + 1}');
      }
    }
    return missing;
  }

  // Single-item fallback — same shape the AI-006 adapter already accepts.
  if (_text(parameters, 'lineItemName') == null) return const [];
  if (provided(parameters['lineItemUnitPriceCents'])) return const [];
  return ['lineItemUnitPriceCents'];
}

/// The question the user reads when a price is missing, naming what is missing.
String _priceQuestion(List<String> unpriced) {
  if (unpriced.length == 1 && unpriced.single == 'lineItemUnitPriceCents') {
    return 'Qual o preço unitário do item?';
  }
  final shown = unpriced.take(3).join(', ');
  final rest = unpriced.length > 3 ? ' e mais ${unpriced.length - 3}' : '';
  return 'Faltou o preço unitário de: $shown$rest. '
      'Qual o valor de cada item? (Se for sem custo, diga que é cortesia.)';
}

/// Resultado da conferência dos vínculos de catálogo de uma proposta.
///
/// A distinção entre **bloqueio** e **aviso** é deliberada:
///
/// * `catalogItemId` de uma LINHA que não existe → bloqueia. A linha é o objeto
///   comercial: o preço, o vínculo e a rastreabilidade vivem nela. Persistir um
///   id que não resolve cria exatamente o tipo de dado que a clonagem defeituosa
///   produziu — um orçamento que parece certo e não é.
/// * `catalogItemId` de um COMPONENTE que não existe → mantém o componente e
///   **descarta só o id**, avisando. O componente é um snapshot (nome, unidade,
///   tipo, categoria, quantidade) e o dinheiro mora na linha do pacote; remover
///   a composição inteira por causa de um vínculo quebrado destruiria
///   informação boa. O aviso garante que a perda não é silenciosa.
class _CatalogCheck {
  const _CatalogCheck({
    required this.draft,
    this.unresolvedItems = const [],
    this.duplicatedItems = const [],
    this.detachedComponents = const [],
    this.verified = false,
  });

  /// Proposta com os vínculos de componente inválidos já removidos.
  final Quote draft;

  /// Nomes das linhas cujo `catalogItemId` não existe no catálogo.
  final List<String> unresolvedItems;

  /// Nomes das linhas que repetem o `catalogItemId` de outra linha.
  final List<String> duplicatedItems;

  /// `nome do componente (id)` cujo vínculo foi descartado.
  final List<String> detachedComponents;

  /// `true` quando havia catálogo para conferir — `false` não é aprovação.
  final bool verified;

  bool get blocked => unresolvedItems.isNotEmpty || duplicatedItems.isNotEmpty;
}

class QuoteCreateWritePort implements AgentModuleWritePort {
  QuoteCreateWritePort({
    required this.createDraft,
    required this.readById,
    this.listAll,
    this.companySnapshotPort,
    this.findCatalogItem,
    this.listClients,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Persists the draft through the existing creation flow (idempotent per id,
  /// atomic transaction, forced to [QuoteStatus.draft]).
  final Future<QuoteDraftCreationOutcome> Function(Quote draft) createDraft;

  /// Reads a quote back from the same persistence.
  final Future<Quote?> Function(String id) readById;

  /// Every quote already in the ERP (read-only).
  ///
  /// Exists for one reason: resolve a **repeated proposal** to the draft that
  /// already represents it. The derived id alone cannot do that — the earlier
  /// id generations are not reproducible (the first hashed a `sessionId` plus a
  /// single-use confirmation token, the second hashed the wall-clock day), so a
  /// real draft such as `asst-quote-794ae6993318be35` can only be recognised by
  /// comparing the proposal itself. Optional: without it the port still never
  /// duplicates a proposal it resolved by id.
  final Future<List<Quote>> Function()? listAll;

  /// Freezes (and, on failure, releases) the issuer snapshot. Optional: with no
  /// port the draft is created without an issuer and the caller is told.
  final AssistantQuoteCompanySnapshotPort? companySnapshotPort;

  /// Looks a catalogue item up by id — the only way to know whether the id a
  /// model relayed actually exists.
  ///
  /// Optional so the port keeps working where no catalogue is wired, but when
  /// present it is **mandatory proof**: an item id that does not resolve blocks
  /// the write, and a package component id that does not resolve is dropped
  /// from the snapshot (and reported) instead of being persisted as a dangling
  /// reference. `null` means "no catalogue wired", not "id is valid".
  final Future<CatalogItem?> Function(String id)? findCatalogItem;

  /// Every registered client (read-only) — used to **link** the quote to the
  /// client record instead of freezing a naked name.
  ///
  /// A draft whose `sourceClientId` is null cannot be edited in the ERP: the
  /// form resolves the client by id and refuses to save without one. The
  /// assistant creates quotes by *name*, so without this lookup every quote it
  /// produces is a dead end for editing. Linking only happens on an
  /// unambiguous exact name match; a missing or ambiguous name is left exactly
  /// as before (no guess).
  final Future<List<Client>> Function()? listClients;

  final DateTime Function() _clock;

  @override
  String get operation => 'create_quote';

  @override
  String get module => _quotesModule;

  /// Confere os vínculos de catálogo da proposta **antes** de qualquer escrita.
  ///
  /// Um id vindo do modelo (ou de uma leitura antiga) não é prova de existência:
  /// é uma afirmação a verificar. Este método é a única barreira entre "o modelo
  /// disse" e "o banco afirma", e roda tanto na preparação (para o usuário ver o
  /// bloqueio **antes** de confirmar) quanto na execução (defesa em profundidade,
  /// porque `execute` pode ser chamado sem `prepare`).
  Future<_CatalogCheck> _checkCatalog(Quote draft) async {
    final lookup = findCatalogItem;
    if (lookup == null) {
      // Sem catálogo ligado não há o que provar. A proposta segue, e nenhum
      // campo do resultado afirma que o vínculo foi verificado.
      return _CatalogCheck(draft: draft);
    }

    final unresolved = <String>[];
    final detached = <String>[];
    final seenIds = <String, String>{}; // id -> primeira linha que o usou
    final duplicated = <String>[];

    final checkedItems = <QuoteLineItem>[];
    for (final item in draft.items) {
      final id = item.catalogItemId?.trim();
      if (id != null && id.isNotEmpty) {
        final CatalogItem? found;
        try {
          found = await lookup(id);
        } catch (_) {
          // Não conseguir consultar não é o mesmo que "não existe": gravar em
          // cima da dúvida é como um vínculo inválido entra no banco.
          unresolved.add(item.name);
          checkedItems.add(item);
          continue;
        }
        if (found == null) {
          unresolved.add(item.name);
          checkedItems.add(item);
          continue;
        }
        final previous = seenIds[id];
        if (previous != null) {
          if (!duplicated.contains(item.name)) duplicated.add(item.name);
        } else {
          seenIds[id] = item.name;
        }
      }

      final components = item.packageComponents;
      if (components == null) {
        checkedItems.add(item);
        continue;
      }
      var changed = false;
      final kept = <QuotePackageComponentSnapshot>[];
      for (final component in components) {
        final componentId = component.catalogItemId?.trim();
        if (componentId == null || componentId.isEmpty) {
          kept.add(component);
          continue;
        }
        CatalogItem? found;
        try {
          found = await lookup(componentId);
        } catch (_) {
          found = null;
        }
        if (found == null) {
          // Mantém a composição, descarta só o vínculo quebrado.
          kept.add(component.copyWith(clearCatalogItemId: true));
          detached.add('${component.name} ($componentId)');
          changed = true;
        } else {
          kept.add(component);
        }
      }
      checkedItems.add(
        changed ? item.copyWith(packageComponents: kept) : item,
      );
    }

    return _CatalogCheck(
      draft: draft.copyWith(items: checkedItems),
      unresolvedItems: unresolved,
      duplicatedItems: duplicated,
      detachedComponents: detached,
      verified: true,
    );
  }

  /// A pergunta que o usuário lê quando um vínculo de catálogo não resolve.
  static String _catalogQuestion(_CatalogCheck check) {
    if (check.unresolvedItems.isNotEmpty) {
      final shown = check.unresolvedItems.take(3).join(', ');
      final rest = check.unresolvedItems.length > 3
          ? ' e mais ${check.unresolvedItems.length - 3}'
          : '';
      return 'Não encontrei no catálogo: $shown$rest. '
          'Esses itens precisam vir do catálogo para o orçamento manter o '
          'vínculo e o preço. Quer que eu busque os itens corretos?';
    }
    final shown = check.duplicatedItems.take(3).join(', ');
    return 'O mesmo item do catálogo aparece mais de uma vez: $shown. '
        'Junte as linhas em uma só (somando as quantidades) para não duplicar '
        'o item no orçamento.';
  }

  /// Aviso das composições que perderam apenas o vínculo de catálogo.
  static String? _detachedComponentNotice(_CatalogCheck check) {
    if (check.detachedComponents.isEmpty) return null;
    final shown = check.detachedComponents.take(3).join(', ');
    final rest = check.detachedComponents.length > 3
        ? ' e mais ${check.detachedComponents.length - 3}'
        : '';
    return 'Componentes mantidos na composição sem vínculo de catálogo '
        '(o item não existe mais no catálogo): $shown$rest.';
  }

  /// Vincula o orçamento ao cadastro do cliente quando o nome informado
  /// identifica **um único** cliente.
  ///
  /// Sem isso, todo orçamento criado pelo assistente nasce com
  /// `sourceClientId` nulo — e a tela de edição, que resolve o cliente por id,
  /// recusa salvar. O vínculo é feito por igualdade exata (sem acento/caixa),
  /// sobre nome e nome fantasia; nome ausente ou ambíguo fica sem vínculo, em
  /// vez de escolher um cliente no escuro.
  Future<Quote> _linkClient(Quote draft) async {
    final list = listClients;
    if (list == null) return draft;
    if (draft.clientSnapshot.sourceClientId != null) return draft;

    final wanted = QuoteProposalIdentity.normalize(
      draft.clientSnapshot.displayName,
    );
    if (wanted.isEmpty ||
        wanted ==
            QuoteProposalIdentity.normalize(placeholderClientName)) {
      return draft;
    }

    final List<Client> clients;
    try {
      clients = await list();
    } catch (_) {
      return draft;
    }

    final matches = [
      for (final client in clients)
        if (QuoteProposalIdentity.normalize(client.name) == wanted ||
            QuoteProposalIdentity.normalize(client.tradeName) == wanted)
          client,
    ];
    if (matches.length != 1) return draft;

    return draft.copyWith(
      clientSnapshot: QuoteClientSnapshot.fromClient(matches.single),
    );
  }

  // ------------------------------------------------------------- preparation

  /// Observações de uma cópia: procedência **sem valores**.
  ///
  /// A cópia nasce com um texto que cita o desconto do momento ("desconto de
  /// R$ 2.800,00"). Depois de qualquer edição esse número deixa de ser verdade
  /// — e é o texto que vai no PDF. [QuoteCloneNote] troca a frase volátil pela
  /// procedência estável, o que também mantém a identidade da proposta igual
  /// entre tentativas de reenvio (o modelo reescreve a observação a cada uma).
  Quote _withCloneNotes(Quote draft, Map<String, Object?> parameters) {
    final source =
        QuoteCloneNote.sourceNumberFromOperation(
          _text(parameters, 'operationId'),
        ) ??
        QuoteCloneNote.sourceNumber(draft.notes);
    if (source == null) return draft;
    final notes = QuoteCloneNote.normalize(draft.notes, sourceNumber: source);
    if (notes == draft.notes) return draft;
    return draft.copyWith(notes: notes, clearNotes: notes == null);
  }

  @override
  Future<AgentWritePreparation> prepare(Map<String, Object?> parameters) async {
    final draft = _withCloneNotes(
      await _linkClient(_draftFrom(parameters)),
      parameters,
    );

    final clientName = draft.clientSnapshot.displayName.trim();
    if (clientName.isEmpty ||
        clientName == QuoteCreateWritePort.placeholderClientName) {
      return AgentWritePreparation.blocked(
        question: 'Para qual cliente é esse orçamento?',
        missingSlots: const ['clientDisplayName'],
      );
    }

    if (draft.items.isEmpty) {
      return AgentWritePreparation.blocked(
        question: 'Quais itens (equipamentos ou serviços) entram no orçamento?',
        missingSlots: const ['items'],
      );
    }

    final unpriced = _itemsMissingPrice(parameters);
    if (unpriced.isNotEmpty) {
      return AgentWritePreparation.blocked(
        question: _priceQuestion(unpriced),
        missingSlots: const ['unitPriceCents'],
      );
    }

    // Confere os vínculos de catálogo ANTES de o usuário confirmar: um id
    // inexistente precisa aparecer como pergunta, não como surpresa depois da
    // gravação.
    final catalog = await _checkCatalog(draft);
    if (catalog.blocked) {
      return AgentWritePreparation.blocked(
        question: _catalogQuestion(catalog),
        missingSlots: [
          if (catalog.unresolvedItems.isNotEmpty) 'catalogItemId',
          if (catalog.duplicatedItems.isNotEmpty) 'uniqueCatalogItemId',
        ],
      );
    }
    final checked = catalog.draft;

    final itemsToPersist = [
      for (final item in checked.items)
        QuoteCalculator.withCalculatedLineTotal(item),
    ];
    final subtotal = itemsToPersist.fold<int>(
      0,
      (sum, item) => sum + item.lineTotalCents,
    );
    final total = subtotal - checked.discountCents + checked.freightCents;

    // FASE 4F — a confirmação é a ÚNICA coisa que o usuário vê antes de gravar
    // (o engine substitui o texto do modelo pelo resumo do Write Guard). Um
    // resumo de uma linha ("1 item(ns), total X") não permite conferir
    // quantidade, preço unitário, desconto nem frete — e foi assim que um total
    // informado pelo usuário entrou como preço unitário sem ninguém notar. A
    // proposta abaixo mostra a conta inteira, nas mesmas unidades que serão
    // persistidas e relidas.
    final lines = StringBuffer()
      ..writeln(
        'Vou criar o rascunho do orçamento para "$clientName" com '
        '${itemsToPersist.length} item(ns):',
      );
    for (final item in itemsToPersist) {
      lines.writeln(
        '- ${item.name}: ${_formatQuantity(item.quantity)} × '
        '${_money(item.unitPriceCents)} = ${_money(item.lineTotalCents)}',
      );
    }
    lines.writeln('Subtotal: ${_money(subtotal)}');
    if (draft.discountCents != 0) {
      lines.writeln('Desconto: ${_money(draft.discountCents)}');
    }
    if (draft.freightCents != 0) {
      lines.writeln('Frete: ${_money(draft.freightCents)}');
    }
    // A divergência de preço é registrada pelo agente em `notes`; sem esta
    // linha ela nunca chegaria ao usuário, porque o resumo substitui o texto
    // do modelo no pedido de confirmação.
    final notes = draft.notes?.trim();
    if (notes != null && notes.isNotEmpty) {
      lines.writeln('Observações: $notes');
    }
    final detachedNotice = _detachedComponentNotice(catalog);
    if (detachedNotice != null) {
      lines.writeln('Atenção: $detachedNotice');
    }
    lines.writeln('Total: ${_money(total)}. Confirma?');

    return AgentWritePreparation(
      canProceed: true,
      summary: lines.toString().trimRight(),

      preview: AgentWritePreview(
        operation: operation,
        module: module,
        parameters: parameters,
        changes: [
          'Criar orçamento (rascunho) para $clientName',
          if (draft.eventSnapshot.name != null)
            'Evento: ${draft.eventSnapshot.name}',
          for (final item in itemsToPersist)
            '${item.name}: ${_formatQuantity(item.quantity)} × '
                '${_money(item.unitPriceCents)} = ${_money(item.lineTotalCents)}',
          if (draft.discountCents != 0)
            'Desconto: ${_money(draft.discountCents)}',
          if (draft.freightCents != 0) 'Frete: ${_money(draft.freightCents)}',
          ?detachedNotice,
          'Total: ${_money(total)}',
        ],
      ),
    );
  }

  /// Placeholder used by conversions when no client was given — it is treated
  /// as "missing" by [prepare] so an unnamed draft is never silently created.
  static const String placeholderClientName = 'Cliente (assistente)';

  // ---------------------------------------------------------------- execution

  @override
  Future<AgentWriteOutcome> execute(Map<String, Object?> parameters) async {
    final draft = _withCloneNotes(
      await _linkClient(_draftFrom(parameters)),
      parameters,
    );

    final clientName = draft.clientSnapshot.displayName.trim();
    if (clientName.isEmpty ||
        clientName == placeholderClientName) {
      return AgentWriteOutcome.failure('o orçamento precisa de um cliente');
    }
    if (draft.items.isEmpty) {
      return AgentWriteOutcome.failure('o orçamento precisa de pelo menos um item');
    }

    final unpriced = _itemsMissingPrice(parameters);
    if (unpriced.isNotEmpty) {
      return AgentWriteOutcome.failure(
        'faltou o preço unitário de ${unpriced.length} item(ns); '
        'nada foi gravado para não criar um orçamento de R\$ 0,00',
      );
    }

    // DEFESA EM PROFUNDIDADE — `execute` pode ser chamado sem `prepare`, então
    // o vínculo de catálogo é conferido aqui também. Nunca se grava um id que
    // não resolve.
    final catalog = await _checkCatalog(draft);
    if (catalog.blocked) {
      return AgentWriteOutcome.failure(
        catalog.unresolvedItems.isNotEmpty
            ? 'o catálogo não tem ${catalog.unresolvedItems.length} item(ns) '
                  'informado(s) (${catalog.unresolvedItems.take(3).join(', ')}); '
                  'nada foi gravado para não criar vínculo inválido'
            : 'o mesmo item do catálogo aparece em mais de uma linha '
                  '(${catalog.duplicatedItems.take(3).join(', ')}); '
                  'nada foi gravado para não duplicar o item',
      );
    }
    final checked = catalog.draft;
    final detachedNotice = _detachedComponentNotice(catalog);

    final timestamp = _clock();
    final operationId = _text(parameters, 'operationId');

    // RESOLVE the operation BEFORE writing: which draft already represents this
    // proposal, if any? A repeated operation must return the draft it created —
    // never a second one.
    final resolution = await _resolveOperation(
      checked,
      operationId: operationId,
    );
    if (resolution.conflict != null) {
      return AgentWriteOutcome.failure(resolution.conflict!);
    }
    final quoteId = resolution.quoteId;
    final existing = resolution.existing;

    // A proposal that already has a draft is already done: nothing is frozen and
    // nothing is inserted. The read-back below still decides — and a proposal
    // that was never written goes through the normal write path.
    if (existing != null) {
      if (existing.status != QuoteStatus.draft) {
        return AgentWriteOutcome.failure(
          'esta operação já gerou o orçamento ${existing.number}, que está '
          '${existing.status.label.toLowerCase()} — nada foi criado',
        );
      }
      final reusedCheck = await _verify(readBackId: quoteId, agreed: checked);
      if (reusedCheck.succeeded && reusedCheck.verified) {
        return _reused(reusedCheck, quoteId, operationId: operationId);
      }
      // REPLAY TERMINAL — a operação nomeada já produziu este rascunho.
      //
      // Recusar aqui era o laço de reenvio: o modelo repete o mesmo
      // `operationId`, reescreve a observação e a conferência nunca fecha,
      // porque este caminho não altera o rascunho existente. Como o
      // `operationId` **nomeia** a operação, o rascunho que ele gerou é a
      // resposta certa — factual, com o que está gravado, e sem pedir reenvio.
      //
      // Sem `operationId` não há essa garantia: o id foi *derivado* da proposta,
      // então um rascunho divergente ali é colisão, não replay. Esse caso
      // continua sendo recusa — fundir duas propostas em silêncio seria pior.
      if (operationId != null) {
        return _replay(existing, checked, operationId: operationId);
      }
      return reusedCheck;
    }

    // 1. Freeze the issuer BEFORE persisting.
    QuoteNewDraftCompanySnapshotResult? captured;
    if (companySnapshotPort != null) {
      try {
        captured = await companySnapshotPort!.capture(
          quoteId: quoteId,
          timestamp: timestamp,
        );
      } catch (_) {
        return AgentWriteOutcome.failure(
          'não consegui congelar os dados da empresa emissora',
        );
      }
    }

    final toPersist = checked.copyWith(
      id: quoteId,
      companySnapshot: captured?.snapshot,
      createdAt: timestamp,
      updatedAt: timestamp,
    );

    // 2. Persist (existing creation flow, atomic, forced to draft).
    final QuoteDraftCreationOutcome outcome;
    try {
      outcome = await createDraft(toPersist);
    } catch (_) {
      await _releaseIssuer(captured);
      return AgentWriteOutcome.failure('houve um erro ao gravar o orçamento');
    }

    if (!outcome.success || outcome.quote == null) {
      await _releaseIssuer(captured);
      return AgentWriteOutcome.failure(
        outcome.errorMessage ?? 'não foi possível gravar o orçamento',
      );
    }

    if (outcome.idempotentReplay) {
      // The surviving draft keeps the issuer it was frozen with; only the copy
      // of this attempt is redundant — except when it landed on the reference
      // the persisted draft keeps.
      await _releaseIssuer(
        captured,
        keep: outcome.quote!.companySnapshot?.logoReference,
      );
    }

    final verifiedCheck = await _verify(readBackId: quoteId, agreed: checked);
    if (!verifiedCheck.succeeded || !verifiedCheck.verified) {
      return verifiedCheck;
    }

    return AgentWriteOutcome.verified(
      recordId: verifiedCheck.recordId!,
      data: {
        ...?verifiedCheck.data,
        'created': !outcome.idempotentReplay,
        'alreadyExisted': outcome.idempotentReplay,
        'operationId': operationId,
        'proposalId': quoteId,
        'catalogVerified': catalog.verified,
        'catalogWarning': ?detachedNotice,
      },
    );
  }

  /// WRITE → READ-BACK → VALIDATE. Only a real read of the same persistence
  /// verifies, and the persisted record must be the proposal that was agreed —
  /// not merely a row that happens to carry the resolved id.
  Future<AgentWriteOutcome> _verify({
    required String readBackId,
    required Quote agreed,
  }) async {
    final Quote? readBack;
    try {
      readBack = await readById(readBackId);
    } catch (_) {
      return AgentWriteOutcome.failure(
        'não foi possível confirmar a gravação do orçamento',
        written: true,
      );
    }
    if (readBack == null) {
      return AgentWriteOutcome.failure(
        'o orçamento não apareceu na lista depois de gravar',
        written: true,
      );
    }

    // 4. VALIDATE — the persisted record must match what was agreed.
    if (readBack.status != QuoteStatus.draft) {
      return AgentWriteOutcome.failure(
        'o orçamento foi gravado em um estado inesperado '
        '(${readBack.status.name})',
        written: true,
      );
    }
    if (!QuoteProposalIdentity.sameProposal(readBack, agreed)) {
      return AgentWriteOutcome.failure(
        'o orçamento gravado não corresponde à proposta combinada',
        written: true,
      );
    }

    return AgentWriteOutcome.verified(
      recordId: readBack.id,
      data: {
        'quoteNumber': readBack.number,
        'clientName': readBack.clientSnapshot.displayName,
        'itemCount': readBack.items.length,
        'totalCents': readBack.totalCents,
        'totalLabel': _money(readBack.totalCents),
        'status': readBack.status.name,
        'pdfEligible': readBack.companySnapshot != null,
        if (readBack.companySnapshot == null)
          'warning':
              'Sem o snapshot da empresa emissora: o PDF permanece bloqueado.',
      },
    );
  }

  /// Reports a repeated proposal as what it is: the draft that operation already
  /// created — identified by the number the user can see, and explicitly marked
  /// as not-new so no surface can present it as a fresh creation.
  AgentWriteOutcome _reused(
    AgentWriteOutcome verified,
    String proposalId, {
    required String? operationId,
  }) {
    return AgentWriteOutcome.verified(
      recordId: verified.recordId!,
      data: {
        ...?verified.data,
        'created': false,
        'alreadyExisted': true,
        'operationId': operationId,
        'proposalId': proposalId,
      },
    );
  }

  /// Replay de uma operação que já produziu rascunho, **sem valor volátil**.
  ///
  /// Este caminho nunca escreve e nunca pede reenvio — é o que fecha o laço:
  /// reenviar o mesmo `operationId` com uma observação reescrita pelo modelo
  /// levava a uma recusa eterna, porque a conferência estrita compara um texto
  /// que o rascunho existente não tem. A resposta descreve o que **está
  /// gravado** (leitura de volta, não a proposta), marca `created: false` e, se
  /// houver diferença, diz exatamente onde ela está e que nada foi alterado.
  AgentWriteOutcome _replay(
    Quote persisted,
    Quote agreed, {
    required String? operationId,
  }) {
    final divergences = _divergences(persisted, agreed);
    return AgentWriteOutcome.verified(
      recordId: persisted.id,
      data: {
        'quoteNumber': persisted.number,
        'clientName': persisted.clientSnapshot.displayName,
        'itemCount': persisted.items.length,
        'totalCents': persisted.totalCents,
        'totalLabel': _money(persisted.totalCents),
        'status': persisted.status.name,
        'pdfEligible': persisted.companySnapshot != null,
        'created': false,
        'alreadyExisted': true,
        'operationId': operationId,
        if (divergences.isNotEmpty) 'divergedFields': divergences,
        if (divergences.isNotEmpty)
          'notice':
              'Esta operação já gerou o ${persisted.number}. A tentativa atual '
              'difere em ${divergences.join(', ')}, mas o rascunho existente '
              'não foi alterado — abra o ${persisted.number} para ajustar.',
      },
    );
  }

  /// Em que a tentativa atual difere do rascunho já gravado.
  ///
  /// Só campos comerciais: o que o usuário cobraria diferente. Serve para o
  /// aviso ser específico em vez de "não corresponde".
  static List<String> _divergences(Quote persisted, Quote agreed) {
    final fields = <String>[];
    if (QuoteProposalIdentity.normalize(
          persisted.clientSnapshot.displayName,
        ) !=
        QuoteProposalIdentity.normalize(agreed.clientSnapshot.displayName)) {
      fields.add('cliente');
    }
    if (persisted.discountCents != agreed.discountCents) {
      fields.add('desconto');
    }
    if (persisted.freightCents != agreed.freightCents) {
      fields.add('frete');
    }
    if (persisted.items.length != agreed.items.length ||
        persisted.totalCents != agreed.totalCents) {
      fields.add('itens');
    }
    if (QuoteProposalIdentity.normalize(persisted.notes) !=
        QuoteProposalIdentity.normalize(agreed.notes)) {
      fields.add('observações');
    }
    return fields;
  }

  Future<void> _releaseIssuer(
    QuoteNewDraftCompanySnapshotResult? captured, {
    String? keep,
  }) {
    final port = companySnapshotPort;
    if (port == null || captured == null) return Future.value();
    if (keep != null && captured.copiedLogoReference == keep) {
      return Future.value();
    }
    return port.rollback(captured);
  }

  // ------------------------------------------------------------- conversions

  /// Which draft already represents this operation?
  ///
  /// Resolution order:
  ///
  /// 1. **Explicit `operationId`** — the caller named the operation, so that id
  ///    is authoritative and no equivalence scan is done. This is what keeps two
  ///    proposals with identical commercial fields independent.
  /// 2. **The derived id** — the index for the normal case. Found → repeated
  ///    operation, replay it.
  /// 3. **Proposal equivalence** — a draft that describes exactly this proposal
  ///    under *any* id, including the id generations whose derivation is not
  ///    reproducible today. Without this step a real draft created under an
  ///    older id would be duplicated.
  ///
  /// A proposal already recorded outside `draft` is a conflict, never a second
  /// draft: nothing is written and the caller is told which record it is.
  Future<_OperationResolution> _resolveOperation(
    Quote agreed, {
    required String? operationId,
  }) async {
    final explicit = (operationId?.trim() ?? '').isNotEmpty;
    final derivedId = QuoteProposalIdentity.draftIdFor(
      agreed,
      operationId: operationId,
    );

    final Quote? atDerivedId;
    try {
      atDerivedId = await readById(derivedId);
    } catch (_) {
      // Not being able to read is not the same as "does not exist": creating on
      // top of that guess is exactly how a duplicate is born. Fail instead —
      // nothing is written and nothing is frozen.
      return const _OperationResolution(
        quoteId: '',
        conflict: 'não consegui verificar se este orçamento já existe — '
            'nada foi criado',
      );
    }
    if (atDerivedId != null) {
      return _OperationResolution(quoteId: derivedId, existing: atDerivedId);
    }

    // An explicitly named operation is a different operation even if every
    // commercial field matches: the caller asked for a distinct proposal.
    if (explicit) {
      return _OperationResolution(quoteId: derivedId);
    }

    final reader = listAll;
    if (reader == null) {
      return _OperationResolution(quoteId: derivedId);
    }

    final List<Quote> known;
    try {
      known = await reader();
    } catch (_) {
      return const _OperationResolution(
        quoteId: '',
        conflict: 'não consegui verificar se este orçamento já existe — '
            'nada foi criado',
      );
    }

    Quote? equivalent;
    for (final candidate in known) {
      if (candidate.status != QuoteStatus.draft) continue;
      if (QuoteProposalIdentity.sameProposal(candidate, agreed)) {
        equivalent = candidate;
        break;
      }
    }
    if (equivalent != null) {
      return _OperationResolution(quoteId: equivalent.id, existing: equivalent);
    }

    for (final candidate in known) {
      if (QuoteProposalIdentity.sameProposal(candidate, agreed)) {
        return _OperationResolution(
          quoteId: derivedId,
          conflict:
              'já existe orçamento para esta proposta '
              '(${candidate.number}, ${candidate.status.label.toLowerCase()}) '
              '— nada foi criado',
        );
      }
    }

    return _OperationResolution(quoteId: derivedId);
  }

  Quote _draftFrom(Map<String, Object?> parameters) {
    final clientName =
        _text(parameters, 'clientDisplayName') ??
        _text(parameters, 'clientName') ??
        _text(parameters, 'client') ??
        '';

    final clientType = (_text(parameters, 'clientType') ?? '').toLowerCase();
    final type = switch (clientType) {
      'company' || 'pj' || 'juridica' || 'jurídica' || 'empresa' =>
        QuoteClientType.company,
      _ => QuoteClientType.individual,
    };

    return Quote(
      id: 'pending',
      number: 'IGNORED',
      status: QuoteStatus.draft,
      clientSnapshot: QuoteClientSnapshot(
        type: type,
        displayName: clientName.isEmpty ? placeholderClientName : clientName,
      ),
      eventSnapshot: QuoteEventSnapshot(
        name: _text(parameters, 'eventName'),
        type: _text(parameters, 'eventType'),
        date: _parseDate(parameters['eventDate']),
        venueName: _text(parameters, 'venueName'),
        guestCount: parameters['guestCount'] == null
            ? null
            : _intOr(parameters['guestCount'], 0),
      ),
      items: _itemsFrom(parameters),
      subtotalCents: 0,
      discountCents: _intOr(parameters['discountCents'], 0),
      freightCents: _intOr(parameters['freightCents'], 0),
      totalCents: 0,
      statusHistory: const [],
      notes: _text(parameters, 'notes'),
      createdAt: _clock(),
      updatedAt: _clock(),
    );
  }

  List<QuoteLineItem> _itemsFrom(Map<String, Object?> parameters) {
    final raw = parameters['items'];
    final items = <QuoteLineItem>[];

    if (raw is List) {
      for (final entry in raw) {
        if (entry is! Map) continue;
        final map = entry.cast<String, Object?>();
        final name = _text(map, 'name');
        if (name == null) continue;
        final quantity = _doubleOr(map['quantity'], 1);
        final unitPrice = _intOr(map['unitPriceCents'], 0);
        items.add(
          QuoteLineItem(
            catalogItemId: _text(map, 'catalogItemId'),
            name: name,
            description: _text(map, 'description'),
            unit: _text(map, 'unit') ?? 'un',
            quantity: quantity <= 0 ? 1 : quantity,
            unitPriceCents: unitPrice < 0 ? 0 : unitPrice,
            lineTotalCents: 0,
            packageComponents: _packageComponentsFrom(map),
          ),
        );
      }
      return items;
    }

    // Single-item fallback — same shape the AI-006 adapter already accepts.
    final name = _text(parameters, 'lineItemName');
    if (name == null) return const [];
    final quantity = _doubleOr(parameters['lineItemQuantity'], 1);
    final unitPrice = _intOr(parameters['lineItemUnitPriceCents'], 0);
    return [
      QuoteLineItem(
        name: name,
        unit: _text(parameters, 'lineItemUnit') ?? 'un',
        quantity: quantity <= 0 ? 1 : quantity,
        unitPriceCents: unitPrice < 0 ? 0 : unitPrice,
        lineTotalCents: 0,
      ),
    ];
  }

  /// Package composition carried by a **reproduced** quote item.
  ///
  /// A package is a single commercial line whose money lives on the line, and
  /// its composition lives in `quote_line_package_components`. When the model
  /// relays `components` from `list_quote_equipment`, the clone must persist
  /// them too — otherwise the copy has the right names and prices but silently
  /// loses what is inside each package (ORC-2026-0013/0014 lost it entirely).
  ///
  /// Returns `null` — not an empty list — when the item is not a package:
  /// `QuoteLineItem.isPackageLine` is defined by `packageComponents != null`,
  /// so an empty array must never turn a simple item into a package.
  static List<QuotePackageComponentSnapshot>? _packageComponentsFrom(
    Map<String, Object?> item,
  ) {
    final raw = item['packageComponents'] ?? item['components'];
    if (raw is! List || raw.isEmpty) return null;

    final components = <QuotePackageComponentSnapshot>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final map = entry.cast<String, Object?>();
      final name = _text(map, 'name');
      if (name == null) continue;
      final perPackage = _doubleOr(map['quantityPerPackage'], 1);
      components.add(
        QuotePackageComponentSnapshot(
          catalogItemId: _text(map, 'catalogItemId'),
          name: name,
          unit: _text(map, 'unit') ?? 'un',
          // The snapshot requires both labels. They are descriptive only, so a
          // missing label falls back to the neutral wording the catalogue uses
          // — never an invented category.
          typeLabel: _text(map, 'typeLabel') ?? 'Equipamento',
          categoryLabel: _text(map, 'categoryLabel') ?? 'Geral',
          quantityPerPackage: perPackage <= 0 ? 1 : perPackage,
        ),
      );
    }
    return components.isEmpty ? null : components;
  }

  /// Reads the event date the tool was given.
  ///
  /// The tool schema declares `format: date`, so ISO (`2026-12-10`) is the
  /// contract — but the day a user actually types in this app is `DD/MM/AAAA`,
  /// and a model relaying it verbatim used to lose the date **silently**: the
  /// draft was created with no event date and nothing reported the loss. Both
  /// forms are now accepted, through the same parser the date fields use.
  static DateTime? _parseDate(Object? raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    final iso = DateTime.tryParse(text);
    if (iso != null) return iso;
    return BrazilianDateFormat.tryParse(text);
  }

  static String _formatQuantity(double quantity) {
    if (quantity == quantity.roundToDouble()) {
      return quantity.toInt().toString();
    }
    return quantity.toString();
  }
}

/// Where a repeated operation landed: the draft it already owns, or the id a new
/// draft must use — and, when the proposal is already recorded outside `draft`,
/// why nothing may be created.
class _OperationResolution {
  const _OperationResolution({
    required this.quoteId,
    this.existing,
    this.conflict,
  });

  final String quoteId;
  final Quote? existing;
  final String? conflict;
}
