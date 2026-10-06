import 'agent_mission.dart';

/// FASE 4A — turns mission state into a **structured conclusion** (and, from it,
/// the natural-language answer).
///
/// The conclusion is built from facts only. It never upgrades "não encontrei"
/// into "não existe", never upgrades a tool failure into "está tudo certo", and
/// discloses coverage gaps (e.g. a check whose tool never ran) instead of
/// hiding them.
///
/// FASE 4B — operations and logistics are now **verifiable** through the
/// `list_event_lots` / `list_event_vehicles` reads, so the old blanket gap
/// ("no tool links the event to its lot or vehicles") was replaced by two
/// honest, per-check statements: a coverage gap is reported only when the read
/// genuinely did not run.
class MissionConclusionBuilder {
  const MissionConclusionBuilder();

  AgentMissionResult build(AgentMission mission) {
    final selected = mission.factOf('event_selected') ?? mission.factOf('event');
    final client = mission.factOf('client');
    final quote = mission.factOf('quote');
    final contract = mission.factOf('contract');
    final contractAbsence = mission.factOf('contract_absence');
    final demand = mission.factOf('equipment_demand');
    final availability = mission.factOf('equipment_availability');
    final lots = mission.factOf('event_lots');
    final lotAbsence = mission.factOf('lot_absence');
    final vehicles = mission.factOf('event_vehicles');
    final vehicleAbsence = mission.factOf('vehicle_absence');

    final verifiedPoints = <String>[];
    final problems = <AgentMissionIssue>[];
    final missing = <AgentMissionIssue>[];
    final unverified = <AgentMissionIssue>[];

    // ------------------------------------------------------------- the event
    if (selected != null) {
      verifiedPoints.add(_eventPoint(selected, mission));
    } else if (mission.probes.contains('agenda:day') ||
        mission.probes.contains('agenda:title') ||
        mission.probes.contains('agenda:scan')) {
      missing.add(
        const AgentMissionIssue(
          kind: AgentMissionIssueKind.missing,
          message: 'Não encontrei um evento correspondente ao que foi pedido.',
          sourceTool: 'query_agenda',
        ),
      );
    }

    if (client != null) {
      verifiedPoints.add('Cliente: ${client.attributes['name']}.');
    } else if (quote != null && _clientName(quote) != null) {
      verifiedPoints.add('Cliente: ${_clientName(quote)}.');
    }

    // ------------------------------------------------------------- the quote
    if (quote != null) {
      verifiedPoints.add(_quotePoint(quote));
      final status = quote.attributes['status']?.toString();
      if (status != null && _quoteIsPending(status)) {
        problems.add(
          AgentMissionIssue(
            kind: AgentMissionIssueKind.problem,
            message: 'O orçamento ${quote.attributes['quoteNumber']} ainda '
                'está com status "$status".',
            sourceTool: 'find_quote',
          ),
        );
      }
    } else if (mission.probes.contains('quote')) {
      missing.add(
        const AgentMissionIssue(
          kind: AgentMissionIssueKind.missing,
          message: 'Não encontrei um orçamento vinculado a esse evento.',
          sourceTool: 'find_quote',
        ),
      );
    }

    // ---------------------------------------------------------- the contract
    if (contract != null) {
      verifiedPoints.add(_contractPoint(contract));
      if (contract.attributes['isActive'] != true) {
        problems.add(
          AgentMissionIssue(
            kind: AgentMissionIssueKind.problem,
            message: 'O contrato ${contract.attributes['contractNumber']} não '
                'está ativo (status ${contract.attributes['status']}).',
            sourceTool: 'check_event_contract',
          ),
        );
      }
    } else if (contractAbsence != null) {
      missing.add(
        AgentMissionIssue(
          kind: AgentMissionIssueKind.missing,
          message: _contractAbsenceMessage(contractAbsence),
          sourceTool: 'check_event_contract',
        ),
      );
    }

    // -------------------------------------------------------- the equipment
    if (demand != null) {
      final total = demand.attributes['totalItems'];
      final totalItems = total is int ? total : 0;
      if (totalItems > 0) {
        verifiedPoints.add(
          'O orçamento prevê $totalItems item(ns) de equipamento.',
        );
      }
    }
    if (availability != null) {
      final ready = availability.attributes['ready'] == true;
      final rawMissing = availability.attributes['missing'];
      final missingNames = <String>[
        if (rawMissing is List)
          for (final item in rawMissing) item.toString(),
      ];
      if (ready) {
        verifiedPoints.add('Os equipamentos previstos estão disponíveis.');
      } else {
        problems.add(
          AgentMissionIssue(
            kind: AgentMissionIssueKind.problem,
            message: missingNames.isEmpty
                ? 'Há equipamentos previstos sem disponibilidade.'
                : 'Sem disponibilidade para: ${missingNames.join(', ')}.',
            sourceTool: 'check_equipment_availability',
          ),
        );
      }
    }

    // --------------------------------------------------------- the operations
    if (lots != null) {
      final total = lots.attributes['totalLots'];
      final totalLots = total is int ? total : 0;
      if (totalLots > 0) {
        verifiedPoints.addAll(_lotPoints(lots));
      }
    } else if (lotAbsence != null) {
      missing.add(
        AgentMissionIssue(
          kind: AgentMissionIssueKind.missing,
          message: _lotAbsenceMessage(lotAbsence),
          sourceTool: 'list_event_lots',
        ),
      );
    }

    // ---------------------------------------------------------- the logistics
    if (vehicles != null) {
      final total = vehicles.attributes['totalVehicles'];
      final totalVehicles = total is int ? total : 0;
      if (totalVehicles > 0) {
        verifiedPoints.add(_vehiclePoint(vehicles));
        problems.addAll(_vehicleProblems(vehicles));
      }
    } else if (vehicleAbsence != null) {
      missing.add(
        AgentMissionIssue(
          kind: AgentMissionIssueKind.missing,
          message: _vehicleAbsenceMessage(vehicleAbsence),
          sourceTool: 'list_event_vehicles',
        ),
      );
    }

    // ------------------------------------------------------ coverage gaps
    if (quote != null && contract == null && contractAbsence == null) {
      unverified.add(
        const AgentMissionIssue(
          kind: AgentMissionIssueKind.unverified,
          message: 'O contrato do evento não foi verificado.',
          sourceTool: 'check_event_contract',
        ),
      );
    }
    if (quote != null && lots == null && lotAbsence == null) {
      unverified.add(
        const AgentMissionIssue(
          kind: AgentMissionIssueKind.unverified,
          message: 'O lote operacional do evento não foi verificado.',
          sourceTool: 'list_event_lots',
        ),
      );
    }
    if (quote != null && vehicles == null && vehicleAbsence == null) {
      unverified.add(
        const AgentMissionIssue(
          kind: AgentMissionIssueKind.unverified,
          message: 'Os veículos do evento não foram verificados.',
          sourceTool: 'list_event_vehicles',
        ),
      );
    }
    for (final error in mission.errors) {
      unverified.add(
        AgentMissionIssue(
          kind: AgentMissionIssueKind.unverified,
          message: error,
        ),
      );
    }

    final issues = [...problems, ...missing, ...unverified];
    final coverage = issues.isEmpty
        ? AgentMissionCoverage.full
        : (verifiedPoints.isEmpty
              ? AgentMissionCoverage.none
              : AgentMissionCoverage.partial);

    // Pendências that are evidence ("not found") vs. gaps, recorded on the
    // mission so the follow-up turns ("E o que está faltando?") read the same
    // state instead of re-investigating.
    for (final issue in [...problems, ...missing]) {
      mission.addUnresolved(issue.message);
    }

    final status = switch (mission.status) {
      AgentMissionStatus.awaitingUser => AgentMissionStatus.awaitingUser,
      _ when issues.isEmpty => AgentMissionStatus.completed,
      // Nothing verified at all + a tool failure: not "partial", it failed.
      _ when verifiedPoints.isEmpty && mission.errors.isNotEmpty =>
        AgentMissionStatus.failed,
      _ => AgentMissionStatus.partial,
    };

    return AgentMissionResult(
      status: status,
      coverage: coverage,
      facts: List.unmodifiable(mission.facts),
      issues: List.unmodifiable(issues),
      verifiedPoints: List.unmodifiable(verifiedPoints),
    );
  }

  /// Natural-language answer derived from the conclusion.
  String describe(AgentMission mission, AgentMissionResult result) {
    final buffer = StringBuffer();
    if (result.verifiedPoints.isEmpty) {
      buffer.write('Não consegui confirmar informações sobre esse evento.');
    } else {
      buffer.write('Sobre o evento, consegui verificar: ');
      buffer.write(result.verifiedPoints.join(' '));
    }

    final problems = result.issuesOf(AgentMissionIssueKind.problem);
    final missing = result.issuesOf(AgentMissionIssueKind.missing);
    final unverified = result.issuesOf(AgentMissionIssueKind.unverified);

    if (problems.isNotEmpty) {
      buffer.write('\n\nPendências encontradas: ');
      buffer.write(problems.map((i) => i.message).join(' '));
    }
    if (missing.isNotEmpty) {
      buffer.write('\n\nO que não encontrei: ');
      buffer.write(missing.map((i) => i.message).join(' '));
    }
    if (unverified.isNotEmpty) {
      buffer.write('\n\nO que não pude verificar: ');
      buffer.write(unverified.map((i) => i.message).join(' '));
    }
    if (problems.isEmpty && missing.isEmpty && unverified.isEmpty) {
      buffer.write(' Não encontrei pendências.');
    }
    return buffer.toString();
  }

  /// The pending items ("E o que está faltando?"), derived from the stored
  /// conclusion — never a fresh investigation.
  String describePending(AgentMissionResult result) {
    final pending = [
      ...result.issuesOf(AgentMissionIssueKind.problem),
      ...result.issuesOf(AgentMissionIssueKind.missing),
    ];
    final unverified = result.issuesOf(AgentMissionIssueKind.unverified);
    if (pending.isEmpty && unverified.isEmpty) {
      return 'Não há nada pendente no que consegui verificar.';
    }
    final buffer = StringBuffer();
    if (pending.isEmpty) {
      buffer.write('Não há pendências nos itens que verifiquei.');
    } else {
      buffer.write('Falta/está pendente: ');
      buffer.write(pending.map((i) => i.message).join(' '));
    }
    if (unverified.isNotEmpty) {
      buffer.write(
        '\n\nAlém disso, ainda não consegui verificar: '
        '${unverified.map((i) => i.message).join(' ')}',
      );
    }
    return buffer.toString();
  }

  /// The actionable items ("E o que precisa ser resolvido?"). Only real,
  /// evidenced problems — absences and gaps are disclosed separately so nothing
  /// is invented.
  String describeToResolve(AgentMissionResult result) {
    final problems = result.issuesOf(AgentMissionIssueKind.problem);
    final missing = result.issuesOf(AgentMissionIssueKind.missing);
    final unverified = result.issuesOf(AgentMissionIssueKind.unverified);
    final buffer = StringBuffer();
    if (problems.isEmpty) {
      buffer.write(
        'Não encontrei nada que precise ser resolvido com base no que '
        'verifiquei.',
      );
    } else {
      buffer.write('Precisa ser resolvido: ');
      buffer.write(problems.map((i) => i.message).join(' '));
    }
    if (missing.isNotEmpty) {
      buffer.write(
        '\n\nAlém disso, há itens não encontrados (podem exigir ação): '
        '${missing.map((i) => i.message).join(' ')}',
      );
    }
    if (unverified.isNotEmpty) {
      buffer.write(
        '\n\nNão posso afirmar sobre: '
        '${unverified.map((i) => i.message).join(' ')}',
      );
    }
    return buffer.toString();
  }

  // ------------------------------------------------------------------ helpers

  String _eventPoint(AgentMissionFact event, AgentMission mission) {
    final title = event.attributes['title']?.toString();
    if (title == null || title.isEmpty) return 'Evento identificado.';
    final day = _dayLabel(event.attributes['startIso']?.toString());
    return day == null
        ? 'Evento identificado: "$title".'
        : 'Evento identificado: "$title" ($day).';
  }

  String _quotePoint(AgentMissionFact quote) {
    final number = quote.attributes['quoteNumber'];
    final status = quote.attributes['status'];
    if (status == null) return 'Orçamento $number vinculado ao evento.';
    return 'Orçamento $number vinculado (status $status).';
  }

  String _contractPoint(AgentMissionFact contract) {
    final number = contract.attributes['contractNumber'];
    final status = contract.attributes['status'];
    return 'Contrato $number com status "$status".';
  }

  String _contractAbsenceMessage(AgentMissionFact absence) {
    final reason = absence.attributes['reason']?.toString();
    return reason == 'no_contract'
        ? 'Não há contrato vinculado a esse evento.'
        : 'Não encontrei contrato para esse evento.';
  }

  List<String> _lotPoints(AgentMissionFact fact) {
    final raw = fact.attributes['lots'];
    final points = <String>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is! Map) continue;
        final number = item['number']?.toString();
        if (number == null || number.isEmpty) continue;
        final label =
            item['statusLabel']?.toString() ?? item['status']?.toString();
        points.add(
          (label == null || label.isEmpty)
              ? 'Lote operacional $number.'
              : 'Lote operacional $number com status "$label".',
        );
      }
    }
    if (points.isEmpty) points.add('Há lote operacional vinculado ao evento.');
    return points;
  }

  String _vehiclePoint(AgentMissionFact fact) {
    final labels = _vehicleLabels(fact);
    if (labels.isEmpty) return 'Há veículo(s) planejado(s) para o evento.';
    return 'Veículos planejados: ${labels.join(', ')}.';
  }

  /// A planned vehicle that is not `available` (maintenance, unavailable or
  /// inactive) is a real operational problem — read straight from the fleet's
  /// cadastral status, never invented.
  List<AgentMissionIssue> _vehicleProblems(AgentMissionFact fact) {
    final raw = fact.attributes['vehicles'];
    final issues = <AgentMissionIssue>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is! Map) continue;
        final status = item['status']?.toString();
        if (status == null || status == 'available') continue;
        final plate = item['plate']?.toString().trim();
        final description = item['description']?.toString().trim();
        final name = (plate != null && plate.isNotEmpty)
            ? plate
            : ((description != null && description.isNotEmpty)
                  ? description
                  : 'o veículo');
        issues.add(
          AgentMissionIssue(
            kind: AgentMissionIssueKind.problem,
            message: 'O veículo $name previsto para o evento está com status '
                '"$status".',
            sourceTool: 'list_event_vehicles',
          ),
        );
      }
    }
    return issues;
  }

  List<String> _vehicleLabels(AgentMissionFact fact) {
    final raw = fact.attributes['vehicles'];
    final labels = <String>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is! Map) continue;
        final plate = item['plate']?.toString().trim();
        final description = item['description']?.toString().trim();
        if (plate != null && plate.isNotEmpty) {
          labels.add(
            (description != null && description.isNotEmpty)
                ? '$plate ($description)'
                : plate,
          );
        } else if (description != null && description.isNotEmpty) {
          labels.add(description);
        }
      }
    }
    return labels;
  }

  String _lotAbsenceMessage(AgentMissionFact absence) {
    final reason = absence.attributes['reason']?.toString();
    return reason == 'quote_not_found'
        ? 'Não encontrei o orçamento do evento para localizar o lote '
              'operacional.'
        : 'Não há lote operacional vinculado a esse evento.';
  }

  String _vehicleAbsenceMessage(AgentMissionFact absence) {
    final reason = absence.attributes['reason']?.toString();
    return reason == 'quote_not_found'
        ? 'Não encontrei o orçamento do evento para localizar os veículos.'
        : 'Não há veículo planejado para esse evento.';
  }

  static bool _quoteIsPending(String status) {
    final normalized = status.toLowerCase();
    return normalized == 'draft' ||
        normalized == 'pending' ||
        normalized == 'open';
  }

  static String? _clientName(AgentMissionFact quote) {
    final name = quote.attributes['client']?.toString().trim();
    return (name == null || name.isEmpty) ? null : name;
  }

  static String? _dayLabel(String? iso) {
    final parsed = DateTime.tryParse(iso ?? '');
    if (parsed == null) return null;
    final d = parsed.day.toString().padLeft(2, '0');
    final m = parsed.month.toString().padLeft(2, '0');
    return '$d/$m/${parsed.year}';
  }
}
