import 'package:uuid/uuid.dart';

import '../models/quote.dart';
import '../models/quote_package_component_snapshot.dart';
import '../models/quote_revision_change.dart';
import '../models/quote_status.dart';
import 'quote_event_revision_policy.dart';
import 'quote_event_snapshot_diff.dart';

/// Motivo pelo qual uma alteração foi recusada.
enum QuoteEventRevisionBlockerReason {
  /// Campo temporal do evento (data/horário) — bloqueado nesta fase.
  temporal,

  /// Campo comercial ou financeiro — fora da exceção de revisão.
  commercial,

  /// Alteração estrutural (id, número, status) — nunca é revisão de dado.
  structural,
}

class QuoteEventRevisionBlocker {
  const QuoteEventRevisionBlocker({
    required this.fieldName,
    required this.reason,
  });

  final String fieldName;
  final QuoteEventRevisionBlockerReason reason;
}

enum QuoteEventRevisionStatus {
  /// Alterações válidas produzidas.
  success,

  /// Orçamento aprovado, porém nada mudou — nada a registrar.
  noChanges,

  /// Só orçamento APROVADO entra no fluxo de revisão.
  notApproved,

  /// Existe ao menos uma alteração recusada; nenhuma alteração é aplicada.
  blocked,

  /// A revisão era válida, mas a gravação falhou. Nada foi persistido.
  persistenceFailed,
}

/// Resultado da tentativa de revisão dos dados do evento.
///
/// Nada é parcial: ou [status] é [QuoteEventRevisionStatus.success] e [quote]
/// traz o orçamento atualizado com TODAS as alterações válidas, ou é recusado e
/// [quote] é nulo. Não existe "aplicou metade".
class QuoteEventRevisionResult {
  const QuoteEventRevisionResult._({
    required this.status,
    this.quote,
    this.changes = const [],
    this.blockers = const [],
    this.errorMessage,
  });

  factory QuoteEventRevisionResult.success({
    required Quote quote,
    required List<QuoteRevisionChange> changes,
  }) => QuoteEventRevisionResult._(
    status: QuoteEventRevisionStatus.success,
    quote: quote,
    changes: changes,
  );

  factory QuoteEventRevisionResult.noChanges(Quote quote) =>
      QuoteEventRevisionResult._(
        status: QuoteEventRevisionStatus.noChanges,
        quote: quote,
      );

  factory QuoteEventRevisionResult.notApproved() =>
      const QuoteEventRevisionResult._(
        status: QuoteEventRevisionStatus.notApproved,
        errorMessage: 'Apenas orçamentos aprovados podem ser revisados.',
      );

  factory QuoteEventRevisionResult.blocked(
    List<QuoteEventRevisionBlocker> blockers,
  ) => QuoteEventRevisionResult._(
    status: QuoteEventRevisionStatus.blocked,
    blockers: blockers,
    errorMessage: _blockedMessage(blockers),
  );

  /// Falha ao gravar uma revisão que era válida. Não há alteração parcial: o
  /// orçamento continua exatamente como estava no banco.
  factory QuoteEventRevisionResult.persistenceFailed() =>
      const QuoteEventRevisionResult._(
        status: QuoteEventRevisionStatus.persistenceFailed,
        errorMessage: 'Não foi possível salvar a correção. Tente novamente.',
      );

  final QuoteEventRevisionStatus status;
  final Quote? quote;
  final List<QuoteRevisionChange> changes;
  final List<QuoteEventRevisionBlocker> blockers;
  final String? errorMessage;

  bool get isSuccess => status == QuoteEventRevisionStatus.success;
  bool get isBlocked => status == QuoteEventRevisionStatus.blocked;

  static String _blockedMessage(List<QuoteEventRevisionBlocker> blockers) {
    final temporal = blockers
        .where((b) => b.reason == QuoteEventRevisionBlockerReason.temporal)
        .map((b) => QuoteEventRevisionPolicy.labelFor(b.fieldName))
        .toList();
    final commercial = blockers
        .where((b) => b.reason == QuoteEventRevisionBlockerReason.commercial)
        .map((b) => QuoteEventRevisionPolicy.labelFor(b.fieldName))
        .toList();

    final parts = <String>[
      if (temporal.isNotEmpty)
        'Data e horário do evento permanecem bloqueados após a aprovação '
            '(${temporal.join(', ')}).',
      if (commercial.isNotEmpty)
        'Alterações comerciais ou financeiras exigem o fluxo comercial '
            'apropriado (${commercial.join(', ')}).',
    ];
    return parts.join(' ');
  }
}

/// Revisão pós-aprovação dos DADOS DO EVENTO de um orçamento.
///
/// Camada de domínio: valida, decide e produz o orçamento atualizado — não
/// persiste. Gravar é responsabilidade de quem chama (o repositório de
/// orçamentos), mantendo este serviço puro e testável.
///
/// Garantias quando a revisão é aceita:
/// * `status` permanece `approved` e `approvedAt` é preservado;
/// * `revision` NÃO é incrementado — correção cadastral não é nova versão
///   comercial do orçamento;
/// * itens, valores, desconto, frete, condições de pagamento e demais dados
///   comerciais ficam intocados;
/// * cada campo alterado gera um registro em `revisionChanges` com
///   `eventDataChanged`, `fieldName`, `beforeValue` e `afterValue`;
/// * o histórico anterior é preservado (os registros são acrescentados ao fim).
///
/// Este serviço não conhece contratos: a imutabilidade do
/// `ContractEventSnapshot` é garantida em outro lugar, e nada aqui escreve
/// neles.
///
/// **Como o chamador deve montar [proposed]:** derivando de [current], por
/// `current.copyWith(eventSnapshot: novoEvento)`. Isso mantém itens, valores e
/// `companySnapshot` fisicamente idênticos. Em especial, `QuoteCompanySnapshot`
/// não define `operator ==` — reconstruí-lo do zero (mesmo com os mesmos
/// valores) é recusado como alteração comercial, e essa recusa é intencional:
/// o snapshot da empresa não é dado que se revise.
class QuoteEventRevisionService {
  QuoteEventRevisionService({
    DateTime Function()? clock,
    String Function()? idGenerator,
  }) : _clock = clock ?? DateTime.now,
       _idGenerator = idGenerator ?? _defaultIdGenerator;

  static const _uuid = Uuid();

  static String _defaultIdGenerator() => _uuid.v7();

  final DateTime Function() _clock;
  final String Function() _idGenerator;

  QuoteEventRevisionResult revise({
    required Quote current,
    required Quote proposed,
  }) {
    if (current.status != QuoteStatus.approved) {
      return QuoteEventRevisionResult.notApproved();
    }

    final blockers = <QuoteEventRevisionBlocker>[
      ..._structuralBlockers(current: current, proposed: proposed),
      ..._commercialBlockers(current: current, proposed: proposed),
    ];

    final eventChanges = QuoteEventSnapshotDiff.compare(
      current: current.eventSnapshot,
      proposed: proposed.eventSnapshot,
    );

    // Campos temporais do evento: bloqueados. São recusados mesmo que sejam a
    // ÚNICA alteração — não existe revisão de data/horário nesta fase.
    for (final change in eventChanges) {
      if (QuoteEventRevisionPolicy.isBlockedTemporal(change.fieldName)) {
        blockers.add(
          QuoteEventRevisionBlocker(
            fieldName: change.fieldName,
            reason: QuoteEventRevisionBlockerReason.temporal,
          ),
        );
      } else if (!QuoteEventRevisionPolicy.canRevise(change.fieldName)) {
        // Rede de segurança: um campo novo no snapshot que ninguém classificou
        // NÃO passa por omissão. Sem isso, ampliar o modelo abriria a revisão
        // silenciosamente para o novo campo.
        blockers.add(
          QuoteEventRevisionBlocker(
            fieldName: change.fieldName,
            reason: QuoteEventRevisionBlockerReason.commercial,
          ),
        );
      }
    }

    if (blockers.isNotEmpty) {
      return QuoteEventRevisionResult.blocked(blockers);
    }

    final revisableChanges = eventChanges
        .where((change) => QuoteEventRevisionPolicy.canRevise(change.fieldName))
        .toList(growable: false);

    if (revisableChanges.isEmpty) {
      return QuoteEventRevisionResult.noChanges(current);
    }

    final now = _clock();
    final registrations = [
      for (final change in revisableChanges)
        QuoteRevisionChange(
          id: _idGenerator(),
          kind: QuoteRevisionChangeKind.eventDataChanged,
          description: _describe(change),
          fieldName: change.fieldName,
          beforeValue: change.beforeValue,
          afterValue: change.afterValue,
          changedAt: now,
        ),
    ];

    // `copyWith` sem `status`, `approvedAt` e `revision` preserva exatamente os
    // três — a aprovação continua válida e o contador de revisão não se move.
    // O histórico anterior é mantido e os novos registros entram no fim, na
    // ordem canônica dos campos.
    final revised = current.copyWith(
      eventSnapshot: proposed.eventSnapshot,
      revisionChanges: [...current.revisionChanges, ...registrations],
      updatedAt: now,
    );

    return QuoteEventRevisionResult.success(
      quote: revised,
      changes: registrations,
    );
  }

  static String _describe(QuoteEventFieldChange change) {
    return '${change.label} alterado de '
        '"${change.beforeValue ?? '—'}" para '
        '"${change.afterValue ?? '—'}"';
  }

  /// Id, número e status identificam o orçamento — não são conteúdo revisável.
  static List<QuoteEventRevisionBlocker> _structuralBlockers({
    required Quote current,
    required Quote proposed,
  }) {
    return [
      if (proposed.id != current.id)
        const QuoteEventRevisionBlocker(
          fieldName: 'id',
          reason: QuoteEventRevisionBlockerReason.structural,
        ),
      if (proposed.number != current.number)
        const QuoteEventRevisionBlocker(
          fieldName: 'number',
          reason: QuoteEventRevisionBlockerReason.structural,
        ),
      if (proposed.status != current.status)
        const QuoteEventRevisionBlocker(
          fieldName: 'status',
          reason: QuoteEventRevisionBlockerReason.structural,
        ),
    ];
  }

  /// Dados comerciais e financeiros: fora da exceção. Se mudaram, a alteração
  /// não é "correção cadastral" e precisa do fluxo comercial apropriado.
  static List<QuoteEventRevisionBlocker> _commercialBlockers({
    required Quote current,
    required Quote proposed,
  }) {
    final blockers = <QuoteEventRevisionBlocker>[];

    void check(String fieldName, bool changed) {
      if (changed) {
        blockers.add(
          QuoteEventRevisionBlocker(
            fieldName: fieldName,
            reason: QuoteEventRevisionBlockerReason.commercial,
          ),
        );
      }
    }

    check('items', !_sameItems(current, proposed));
    check('subtotalCents', proposed.subtotalCents != current.subtotalCents);
    check('discountCents', proposed.discountCents != current.discountCents);
    check('freightCents', proposed.freightCents != current.freightCents);
    check('totalCents', proposed.totalCents != current.totalCents);
    check('paymentTerms', proposed.paymentTerms != current.paymentTerms);
    check('validUntil', proposed.validUntil != current.validUntil);
    check('notes', proposed.notes != current.notes);
    check('internalNotes', proposed.internalNotes != current.internalNotes);
    check('guarantees', proposed.guarantees != current.guarantees);
    check('revision', proposed.revision != current.revision);
    check(
      'clientSnapshot',
      !_sameClientSnapshot(current, proposed),
    );
    check('companySnapshot', !_sameCompanySnapshot(current, proposed));
    check(
      'responsibleName',
      proposed.responsibleName != current.responsibleName,
    );
    // `approvedAt` não é bloqueio por si: se o chamador tentar empurrar a
    // aprovação para outro instante, isso também é alteração estrutural do
    // estado de aprovação e precisa ser recusado.
    check('approvedAt', proposed.approvedAt != current.approvedAt);

    return blockers;
  }

  static bool _sameItems(Quote current, Quote proposed) {
    if (current.items.length != proposed.items.length) return false;
    for (var i = 0; i < current.items.length; i++) {
      final a = current.items[i];
      final b = proposed.items[i];
      if (a.catalogItemId != b.catalogItemId ||
          a.name != b.name ||
          a.description != b.description ||
          a.unit != b.unit ||
          a.quantity != b.quantity ||
          a.unitPriceCents != b.unitPriceCents ||
          a.lineTotalCents != b.lineTotalCents ||
          !_samePackageComponents(a.packageComponents, b.packageComponents)) {
        return false;
      }
    }
    return true;
  }

  /// Comparação campo a campo: nenhum modelo de orçamento define `operator ==`,
  /// então a igualdade estrutural precisa ser explícita aqui. Um campo novo em
  /// [QuotePackageComponentSnapshot] que fique de fora desta lista conta como
  /// "inalterado" — por isso ela acompanha o modelo de perto.
  static bool _samePackageComponents(
    List<QuotePackageComponentSnapshot>? a,
    List<QuotePackageComponentSnapshot>? b,
  ) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].catalogItemId != b[i].catalogItemId ||
          a[i].name != b[i].name ||
          a[i].unit != b[i].unit ||
          a[i].typeLabel != b[i].typeLabel ||
          a[i].categoryLabel != b[i].categoryLabel ||
          a[i].quantityPerPackage != b[i].quantityPerPackage) {
        return false;
      }
    }
    return true;
  }

  static bool _sameClientSnapshot(Quote current, Quote proposed) {
    final a = current.clientSnapshot;
    final b = proposed.clientSnapshot;
    return a.sourceClientId == b.sourceClientId &&
        a.type == b.type &&
        a.displayName == b.displayName &&
        a.phone == b.phone;
  }

  /// O snapshot da empresa não é revisável em nenhuma hipótese. Como ele não
  /// define `operator ==`, a comparação é por identidade: o chamador deve
  /// preservar a instância existente (ver nota no doc do serviço).
  static bool _sameCompanySnapshot(Quote current, Quote proposed) {
    final a = current.companySnapshot;
    final b = proposed.companySnapshot;
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    return a == b;
  }
}
