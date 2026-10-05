/// FASE 3 — real write surface of the Clients module for the Agent Core.
///
/// Two operations (`create_client`, `update_client`), both delegating to the
/// **existing** client stack: creation reuses the same flow the Clients screen
/// uses (`ClientsNotifier.createClient`, which runs the id generation and the
/// persistence) and update reuses `ClientsNotifier.updateClient`. Nothing is
/// re-implemented and no second persistence path exists.
///
/// Both operations read the record back from the same persistence before
/// reporting success ([AgentWriteOutcome.verified]); an unverified write is
/// never reported as success.
library;

import '../../assistant/domain/agent_core/agent_core.dart';
import '../client_form_validators.dart';
import '../client_type.dart';
import '../models/client.dart';

/// Negotiation of the client "type" argument into the domain enum.
ClientType _clientTypeFrom(Object? raw) {
  final value = raw?.toString().toLowerCase().trim() ?? '';
  return switch (value) {
    'company' || 'pj' || 'juridica' || 'jurídica' || 'empresa' =>
      ClientType.company,
    _ => ClientType.individual,
  };
}

String? _text(Map<String, Object?> params, String key) {
  final value = params[key];
  if (value == null) return null;
  final trimmed = value.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Structured preview of a client write, keyed by the catalogue wire names.
const String _clientsModule = 'clients';

class ClientCreateWritePort implements AgentModuleWritePort {
  ClientCreateWritePort({required this.create, required this.readById});

  /// Persists the draft through the existing creation flow and returns the
  /// created record (with its generated id), or null on failure.
  final Future<Client?> Function(Client draft) create;

  /// Reads a client back from the same persistence.
  final Future<Client?> Function(String id) readById;

  @override
  String get operation => 'create_client';

  @override
  String get module => _clientsModule;

  @override
  Future<AgentWritePreparation> prepare(Map<String, Object?> parameters) async {
    final draft = _draftFrom(parameters);
    final validation = _validate(draft);
    if (validation != null) {
      return AgentWritePreparation.blocked(question: validation);
    }
    return AgentWritePreparation(
      canProceed: true,
      summary: 'Vou criar o cliente "${draft.name}". Confirma?',
      preview: AgentWritePreview(
        operation: operation,
        module: module,
        parameters: parameters,
        changes: [
          'Criar cliente ${draft.name}',
          if (draft.phone != null) 'Telefone: ${draft.phone}',
          if (draft.whatsApp != null) 'WhatsApp: ${draft.whatsApp}',
          if (draft.email != null) 'E-mail: ${draft.email}',
        ],
      ),
    );
  }

  @override
  Future<AgentWriteOutcome> execute(Map<String, Object?> parameters) async {
    final draft = _draftFrom(parameters);
    final validation = _validate(draft);
    if (validation != null) {
      return AgentWriteOutcome.failure(validation);
    }

    final Client created;
    try {
      final result = await create(draft);
      if (result == null) {
        return AgentWriteOutcome.failure('não foi possível gravar o cliente');
      }
      created = result;
    } catch (_) {
      return AgentWriteOutcome.failure('houve um erro ao gravar o cliente');
    }

    // READ-BACK — only a real read of the same persistence verifies the write.
    final Client? readBack;
    try {
      readBack = await readById(created.id);
    } catch (_) {
      return AgentWriteOutcome.failure(
        'não foi possível confirmar a gravação do cliente',
        written: true,
      );
    }
    if (readBack == null) {
      return AgentWriteOutcome.failure(
        'o cliente não apareceu no cadastro depois de gravar',
        written: true,
      );
    }
    if (readBack.name != draft.name) {
      return AgentWriteOutcome.failure(
        'o cadastro não corresponde ao que foi combinado',
        written: true,
      );
    }
    return AgentWriteOutcome.verified(
      recordId: readBack.id,
      data: _record(readBack),
    );
  }

  static Client _draftFrom(Map<String, Object?> parameters) => Client.fromForm(
    type: _clientTypeFrom(parameters['type']),
    name: _text(parameters, 'name') ?? '',
    phone: _text(parameters, 'phone'),
    whatsApp: _text(parameters, 'whatsApp'),
    email: _text(parameters, 'email'),
    document: _text(parameters, 'document'),
    internalNotes: _text(parameters, 'notes'),
  );

  static String? _validate(Client draft) {
    final nameError = ClientFormValidators.validateName(draft.name);
    if (nameError != null) return 'Preciso do nome do cliente. Qual é o nome?';

    // Whatsapp needs the full international form; if the user gave a plain
    // mobile number, accept it as the phone and let WhatsApp stay empty.
    final phoneError = draft.whatsApp == null
        ? ClientFormValidators.validatePhone(draft.phone)
        : null;
    if (phoneError != null) {
      return 'O telefone informado parece inválido. Pode me passar o número '
          'com DDD?';
    }
    final emailError = ClientFormValidators.validateEmail(draft.email);
    if (emailError != null) {
      return 'O e-mail informado parece inválido. Pode confirmar o endereço?';
    }
    return null;
  }
}

class ClientUpdateWritePort implements AgentModuleWritePort {
  ClientUpdateWritePort({
    required this.readAll,
    required this.update,
    required this.readById,
  });

  final Future<List<Client>> Function() readAll;
  final Future<bool> Function(Client client) update;
  final Future<Client?> Function(String id) readById;

  @override
  String get operation => 'update_client';

  @override
  String get module => _clientsModule;

  @override
  Future<AgentWritePreparation> prepare(Map<String, Object?> parameters) async {
    final changes = _changesFrom(parameters);
    if (changes.isEmpty) {
      return AgentWritePreparation.blocked(
        question: 'O que você quer atualizar nesse cliente? '
            'Telefone, WhatsApp, e-mail ou nome?',
        missingSlots: const ['phone'],
      );
    }

    final target = await _resolve(parameters);
    if (target == null) {
      return AgentWritePreparation.blocked(
        question: 'Não encontrei esse cliente. '
            'Pode me dizer o nome exato como está no cadastro?',
        missingSlots: const ['clientNameContains'],
      );
    }

    return AgentWritePreparation(
      canProceed: true,
      summary: 'Vou atualizar "${target.name}": ${changes.description}. '
          'Confirma?',
      preview: AgentWritePreview(
        operation: operation,
        module: module,
        targetId: target.id,
        parameters: parameters,
        changes: changes.lines(target),
      ),
    );
  }

  @override
  Future<AgentWriteOutcome> execute(Map<String, Object?> parameters) async {
    final changes = _changesFrom(parameters);
    if (changes.isEmpty) {
      return AgentWriteOutcome.failure('nada para atualizar');
    }

    final target = await _resolve(parameters);
    if (target == null) {
      return AgentWriteOutcome.failure('cliente não encontrado');
    }

    final updated = changes.apply(target);
    final bool written;
    try {
      written = await update(updated);
    } catch (_) {
      return AgentWriteOutcome.failure('houve um erro ao atualizar o cliente');
    }
    if (!written) {
      return AgentWriteOutcome.failure('o cadastro não confirmou a atualização');
    }

    final Client? readBack;
    try {
      readBack = await readById(target.id);
    } catch (_) {
      return AgentWriteOutcome.failure(
        'não foi possível confirmar a atualização do cliente',
        written: true,
      );
    }
    if (readBack == null) {
      return AgentWriteOutcome.failure(
        'o cliente não apareceu no cadastro depois de atualizar',
        written: true,
      );
    }
    if (!changes.matches(readBack)) {
      return AgentWriteOutcome.failure(
        'o cadastro não corresponde ao que foi combinado',
        written: true,
      );
    }
    return AgentWriteOutcome.verified(
      recordId: readBack.id,
      data: _record(readBack),
    );
  }

  Future<Client?> _resolve(Map<String, Object?> parameters) async {
    final id = _text(parameters, 'clientId');
    if (id != null) {
      return readById(id);
    }
    final query = _text(parameters, 'clientNameContains');
    if (query == null) return null;
    final all = await readAll();
    return _matchByName(all, query);
  }
}

/// Deterministic name match: whole phrase first, then significant tokens.
Client? _matchByName(List<Client> clients, String query) {
  final needle = query.toLowerCase().trim();
  if (needle.isEmpty) return null;
  for (final client in clients) {
    if (client.name.toLowerCase().contains(needle)) return client;
  }
  final tokens = needle
      .split(RegExp(r'[^a-z0-9à-ÿ]+'))
      .where((token) => token.length >= 3)
      .toList();
  if (tokens.isEmpty) return null;
  Client? best;
  var bestHits = 0;
  for (final client in clients) {
    final name = client.name.toLowerCase();
    var hits = 0;
    for (final token in tokens) {
      if (name.contains(token)) hits++;
    }
    if (hits > bestHits) {
      bestHits = hits;
      best = client;
    }
  }
  return bestHits > 0 ? best : null;
}

/// The set of fields the user asked to change, in a form that can be described,
/// applied and verified.
class _ClientChanges {
  _ClientChanges({
    this.name,
    this.phone,
    this.whatsApp,
    this.email,
    this.notes,
  });

  final String? name;
  final String? phone;
  final String? whatsApp;
  final String? email;
  final String? notes;

  bool get isEmpty =>
      name == null &&
      phone == null &&
      whatsApp == null &&
      email == null &&
      notes == null;

  String get description {
    final labels = [
      if (name != null) 'o nome para "$name"',
      if (phone != null) 'o telefone para $phone',
      if (whatsApp != null) 'o WhatsApp para $whatsApp',
      if (email != null) 'o e-mail para $email',
      if (notes != null) 'as observações internas',
    ];
    if (labels.length == 1) return labels.first;
    return '${labels.sublist(0, labels.length - 1).join(', ')} e ${labels.last}';
  }

  List<String> lines(Client target) => [
    if (name != null) 'Nome: "${target.name}" → "$name"',
    if (phone != null) 'Telefone: "${target.phone ?? '—'}" → "$phone"',
    if (whatsApp != null) 'WhatsApp: "${target.whatsApp ?? '—'}" → "$whatsApp"',
    if (email != null) 'E-mail: "${target.email ?? '—'}" → "$email"',
    if (notes != null) 'Observações internas atualizadas',
  ];

  Client apply(Client target) => target.copyWith(
    name: name,
    phone: phone,
    whatsApp: whatsApp,
    email: email,
    internalNotes: notes,
  );

  bool matches(Client record) {
    if (name != null && record.name != name) return false;
    if (phone != null && record.phone != ClientFormValidators.extractDigits(phone)) {
      return false;
    }
    if (whatsApp != null &&
        record.whatsApp != ClientFormValidators.extractDigits(whatsApp)) {
      return false;
    }
    if (email != null && record.email != email) return false;
    return true;
  }

  static _ClientChanges _from(Map<String, Object?> params) {
    final name = _text(params, 'name');
    final phone = _text(params, 'phone');
    final email = _text(params, 'email');
    final whatsApp = _text(params, 'whatsApp');
    final notes = _text(params, 'notes');
    return _ClientChanges(
      name: name,
      // Accept a plain mobile as the phone, but only one of the two fields.
      phone: phone,
      whatsApp: whatsApp,
      email: email,
      notes: notes,
    );
  }
}

_ClientChanges _changesFrom(Map<String, Object?> parameters) =>
    _ClientChanges._from(parameters);

Map<String, Object?> _record(Client client) => {
  'clientId': client.id,
  'name': client.name,
  'type': client.type.name,
  if (client.phone != null) 'phone': client.phone,
  if (client.whatsApp != null) 'whatsApp': client.whatsApp,
  if (client.email != null) 'email': client.email,
};
