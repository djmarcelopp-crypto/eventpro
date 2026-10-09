import 'agent_mission.dart';
import 'agent_tool_result.dart';

/// FASE 4A — turns a tool observation into structured mission facts.
///
/// This is the bridge between the tools' already-structured payloads and the
/// mission state. It adds **no business rule**: it reads the same fields the
/// tools already publish (agenda records, quote records, contract status,
/// availability snapshot) and records them as facts. Absences are never turned
/// into facts — the conclusion builder derives "not found" from a probe that ran
/// and produced no record, which is a different (and honest) statement.
class MissionFactConsolidator {
  const MissionFactConsolidator();

  /// Records [result] into [mission]: the tool used, the probe it ran, the facts
  /// it produced and, for failures, an error the conclusion must respect.
  void consolidate({
    required String toolName,
    required AgentToolResult result,
    required AgentMission mission,
  }) {
    mission.noteTool(toolName);
    final probe = _probeFor(toolName);
    if (probe != null) mission.probes.add(probe);

    if (!result.ok) {
      mission.addError(
        'A consulta "$toolName" não pôde ser concluída'
        '${result.error == null ? '' : ' (${result.error})'}.',
      );
      return;
    }

    final data = result.data;
    if (data is! Map) return;

    switch (toolName) {
      case 'query_agenda':
        _events(data, mission);
      case 'find_quote':
      case 'search_quotes':
        _quotes(data, mission);
      case 'list_quote_equipment':
        _demand(data, mission);
      case 'check_equipment_availability':
        _availability(data, mission);
      case 'check_event_contract':
        _contract(data, mission);
      case 'list_event_lots':
        _lots(data, mission);
      case 'list_event_vehicles':
        _vehicles(data, mission);
      case 'search_client':
      case 'query_inventory':
        _namedRecords(data, mission, toolName);
      default:
        break;
    }
  }

  void _events(Map<dynamic, dynamic> data, AgentMission mission) {
    final records = data['records'];
    if (records is! List) return;
    for (final raw in records) {
      if (raw is! Map) continue;
      final title = raw['title']?.toString().trim();
      if (title == null || title.isEmpty) continue;
      final start = raw['startIso']?.toString();
      mission.addFact(
        AgentMissionFact(
          type: 'event',
          sourceTool: 'query_agenda',
          key: 'event:$title@${start ?? ''}',
          attributes: {
            'title': title,
            'startIso': ?start,
            if (raw['endIso'] != null) 'endIso': raw['endIso'].toString(),
            if (raw['venue'] != null) 'venue': raw['venue'].toString(),
          },
        ),
      );
    }
  }

  void _quotes(Map<dynamic, dynamic> data, AgentMission mission) {
    final records = data['records'];
    if (records is! List) return;
    for (final raw in records) {
      if (raw is! Map) continue;
      final number = raw['quoteNumber']?.toString().trim();
      if (number == null || number.isEmpty) continue;
      mission.addFact(
        AgentMissionFact(
          type: 'quote',
          sourceTool: 'find_quote',
          key: 'quote:$number',
          attributes: {
            'quoteNumber': number,
            if (raw['quoteId'] != null) 'quoteId': raw['quoteId'].toString(),
            if (raw['status'] != null) 'status': raw['status'].toString(),
            if (raw['client'] != null) 'client': raw['client'].toString(),
            if (raw['eventName'] != null)
              'eventName': raw['eventName'].toString(),
            if (raw['eventDateIso'] != null)
              'eventDateIso': raw['eventDateIso'].toString(),
            if (raw['totalCents'] != null) 'totalCents': raw['totalCents'],
          },
        ),
      );
    }
  }

  void _demand(Map<dynamic, dynamic> data, AgentMission mission) {
    final items = data['items'];
    final names = <String>[];
    final lines = <Map<String, Object?>>[];
    if (items is List) {
      for (final raw in items) {
        if (raw is! Map) continue;
        final name =
            (raw['name'] ?? raw['equipmentName'])?.toString().trim() ?? '';
        final quantity = raw['quantity'];
        if (name.isEmpty) continue;
        names.add(name);
        lines.add({'equipmentName': name, 'quantity': quantity});
      }
    }
    final quoteNumber = data['quoteNumber']?.toString();
    mission.addFact(
      AgentMissionFact(
        type: 'equipment_demand',
        sourceTool: 'list_quote_equipment',
        key: 'equipment_demand:${quoteNumber ?? ''}',
        attributes: {
          'quoteNumber': ?quoteNumber,
          'totalItems': names.length,
          'departmentNames': names,
          'items': lines,
        },
      ),
    );
  }

  void _availability(Map<dynamic, dynamic> data, AgentMission mission) {
    final missing = <String>[];
    final rawMissing = data['missing'];
    if (rawMissing is List) {
      for (final item in rawMissing) {
        if (item != null && item.toString().trim().isNotEmpty) {
          missing.add(item.toString().trim());
        }
      }
    }
    final items = <Map<String, Object?>>[];
    final rawItems = data['items'];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        items.add({
          'equipmentName': raw['equipmentName'],
          'totalQuantity': raw['totalQuantity'],
          'reservedQuantity': raw['reservedQuantity'],
          'availableQuantity': raw['availableQuantity'],
          'level': raw['level'],
        });
      }
    }
    mission.addFact(
      AgentMissionFact(
        type: 'equipment_availability',
        sourceTool: 'check_equipment_availability',
        key: 'equipment_availability:${missing.join('|')}',
        attributes: {
          'ready': data['ready'] == true,
          'missing': missing,
          'items': items,
        },
      ),
    );
  }

  void _contract(Map<dynamic, dynamic> data, AgentMission mission) {
    final found = data['found'] == true;
    if (!found) {
      mission.addFact(
        AgentMissionFact(
          type: 'contract_absence',
          sourceTool: 'check_event_contract',
          key: 'contract_absence:${data['quoteNumber'] ?? data['reason'] ?? ''}',
          attributes: {
            if (data['reason'] != null) 'reason': data['reason'].toString(),
            if (data['quoteNumber'] != null)
              'quoteNumber': data['quoteNumber'].toString(),
            if (data['client'] != null) 'client': data['client'].toString(),
            if (data['eventName'] != null)
              'eventName': data['eventName'].toString(),
          },
        ),
      );
      return;
    }
    mission.addFact(
      AgentMissionFact(
        type: 'contract',
        sourceTool: 'check_event_contract',
        key: 'contract:${data['contractNumber'] ?? ''}',
        attributes: {
          if (data['contractNumber'] != null)
            'contractNumber': data['contractNumber'].toString(),
          if (data['status'] != null) 'status': data['status'].toString(),
          if (data['isActive'] != null) 'isActive': data['isActive'] == true,
          if (data['quoteNumber'] != null)
            'quoteNumber': data['quoteNumber'].toString(),
          if (data['client'] != null) 'client': data['client'].toString(),
          if (data['eventName'] != null)
            'eventName': data['eventName'].toString(),
          if (data['signedAtIso'] != null)
            'signedAtIso': data['signedAtIso'].toString(),
        },
      ),
    );
  }

  void _namedRecords(
    Map<dynamic, dynamic> data,
    AgentMission mission,
    String toolName,
  ) {
    final records = data['records'];
    if (records is! List) return;
    for (final raw in records) {
      if (raw is! Map) continue;
      final name = raw['displayName']?.toString().trim();
      if (name == null || name.isEmpty) continue;
      final attributes = raw['attributes'];
      mission.addFact(
        AgentMissionFact(
          type: toolName == 'search_client' ? 'client' : 'record',
          sourceTool: toolName,
          key: '${toolName == 'search_client' ? 'client' : 'record'}:$name',
          attributes: {
            'name': name,
            if (attributes is Map && attributes['id'] != null)
              'id': attributes['id'].toString(),
          },
        ),
      );
    }
  }

  /// FASE 4B — the operational lot(s) linked to the event. Presence is a fact;
  /// absence is recorded as a `lot_absence` fact (evidence), never as an error.
  void _lots(Map<dynamic, dynamic> data, AgentMission mission) {
    final found = data['found'] == true;
    if (!found) {
      mission.addFact(
        AgentMissionFact(
          type: 'lot_absence',
          sourceTool: 'list_event_lots',
          key: 'lot_absence:${data['quoteNumber'] ?? data['reason'] ?? ''}',
          attributes: {
            if (data['reason'] != null) 'reason': data['reason'].toString(),
            if (data['quoteNumber'] != null)
              'quoteNumber': data['quoteNumber'].toString(),
            if (data['client'] != null) 'client': data['client'].toString(),
            if (data['eventName'] != null)
              'eventName': data['eventName'].toString(),
          },
        ),
      );
      return;
    }
    final lots = <Map<String, Object?>>[];
    final rawLots = data['lots'];
    if (rawLots is List) {
      for (final raw in rawLots) {
        if (raw is! Map) continue;
        lots.add({
          'number': raw['number'],
          'status': raw['status'],
          'statusLabel': raw['statusLabel'],
          if (raw['eventName'] != null)
            'eventName': raw['eventName'].toString(),
          if (raw['eventDateIso'] != null)
            'eventDateIso': raw['eventDateIso'].toString(),
          if (raw['venueName'] != null)
            'venueName': raw['venueName'].toString(),
        });
      }
    }
    mission.addFact(
      AgentMissionFact(
        type: 'event_lots',
        sourceTool: 'list_event_lots',
        key: 'event_lots:${data['quoteNumber'] ?? ''}',
        attributes: {
          if (data['quoteNumber'] != null)
            'quoteNumber': data['quoteNumber'].toString(),
          'totalLots': lots.length,
          'lots': lots,
        },
      ),
    );
  }

  /// FASE 4B — the vehicles planned for the event (Logística).
  void _vehicles(Map<dynamic, dynamic> data, AgentMission mission) {
    final found = data['found'] == true;
    if (!found) {
      mission.addFact(
        AgentMissionFact(
          type: 'vehicle_absence',
          sourceTool: 'list_event_vehicles',
          key: 'vehicle_absence:${data['quoteNumber'] ?? data['reason'] ?? ''}',
          attributes: {
            if (data['reason'] != null) 'reason': data['reason'].toString(),
            if (data['quoteNumber'] != null)
              'quoteNumber': data['quoteNumber'].toString(),
            if (data['client'] != null) 'client': data['client'].toString(),
            if (data['eventName'] != null)
              'eventName': data['eventName'].toString(),
          },
        ),
      );
      return;
    }
    final vehicles = <Map<String, Object?>>[];
    final rawVehicles = data['vehicles'];
    if (rawVehicles is List) {
      for (final raw in rawVehicles) {
        if (raw is! Map) continue;
        vehicles.add({
          if (raw['vehicleId'] != null)
            'vehicleId': raw['vehicleId'].toString(),
          if (raw['plate'] != null) 'plate': raw['plate'].toString(),
          if (raw['description'] != null)
            'description': raw['description'].toString(),
          if (raw['status'] != null) 'status': raw['status'].toString(),
        });
      }
    }
    mission.addFact(
      AgentMissionFact(
        type: 'event_vehicles',
        sourceTool: 'list_event_vehicles',
        key: 'event_vehicles:${data['quoteNumber'] ?? ''}',
        attributes: {
          if (data['quoteNumber'] != null)
            'quoteNumber': data['quoteNumber'].toString(),
          'totalVehicles': vehicles.length,
          'vehicles': vehicles,
        },
      ),
    );
  }

  /// The probe a tool represents, so the conclusion can tell "searched and
  /// found nothing" from "never searched".
  static String? _probeFor(String toolName) => switch (toolName) {
    'query_agenda' => 'agenda:scan',
    'find_quote' || 'search_quotes' => 'quote',
    'check_event_contract' => 'contract',
    'list_quote_equipment' => 'demand',
    'check_equipment_availability' => 'availability',
    'list_event_lots' => 'lots',
    'list_event_vehicles' => 'vehicles',
    'search_client' => 'client',
    _ => null,
  };
}
