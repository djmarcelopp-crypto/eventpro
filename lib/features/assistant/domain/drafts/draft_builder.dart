import 'draft_action.dart';
import 'draft_summary.dart';
import 'draft_types.dart';
import 'draft_validation.dart';

/// CP-2 — builds [DraftAction] proposals from conversation/chat (no execution).
abstract class DraftBuilder {
  DraftAction build(DraftBuildRequest request, {DateTime? createdAt});
}

class LocalDraftBuilder implements DraftBuilder {
  const LocalDraftBuilder();

  /// Required fields per draft type (validation only — no ERP write).
  static const requiredFieldsByType = <DraftType, List<String>>{
    DraftType.client: ['name'],
    DraftType.product: ['name', 'sku'],
    DraftType.package: ['name', 'items'],
    DraftType.event: ['title', 'date'],
    DraftType.contract: ['party', 'startDate'],
    DraftType.supplier: ['name'],
    DraftType.equipment: ['name', 'category'],
    DraftType.agenda: ['title', 'startAt'],
  };

  @override
  DraftAction build(DraftBuildRequest request, {DateTime? createdAt}) {
    final at = (createdAt ?? DateTime.now()).toUtc();
    final type = request.type ?? _inferType(request);
    final proposed = Map<String, Object?>.from(request.proposedFields);
    if (proposed.isEmpty) {
      proposed.addAll(_extractFields(request.sourceText, type));
    }
    final baseline = Map<String, Object?>.from(request.baselineFields);
    final newFields = <String, Object?>{};
    final changedFields = <String, Object?>{};

    for (final entry in proposed.entries) {
      if (!baseline.containsKey(entry.key)) {
        newFields[entry.key] = entry.value;
      } else if (baseline[entry.key] != entry.value) {
        changedFields[entry.key] = entry.value;
      }
    }

    final validation = validateFields(type: type, proposed: proposed);
    final summary = DraftSummary(
      headline: 'Proposta de ${type.labelPt} (rascunho)',
      typeLabel: type.labelPt,
      fieldCount: proposed.length,
      missingCount: validation.missingFields.length,
      validationLabel: validation.severity.labelPt,
      confirmationRequired: true,
    );

    return DraftAction(
      id: request.draftId ?? 'draft-${type.name}-${at.millisecondsSinceEpoch}',
      type: type,
      status: DraftStatus.pending,
      createdAt: at,
      channel: request.channel,
      proposedFields: Map.unmodifiable(proposed),
      baselineFields: Map.unmodifiable(baseline),
      newFields: Map.unmodifiable(newFields),
      changedFields: Map.unmodifiable(changedFields),
      missingRequiredFields: List.unmodifiable(validation.missingFields),
      validation: validation,
      summary: summary,
      confirmationRequired: true,
      sourceText: request.sourceText,
    );
  }

  /// CP-5 — pure field validation.
  static DraftValidationResult validateFields({
    required DraftType type,
    required Map<String, Object?> proposed,
  }) {
    final required = requiredFieldsByType[type] ?? const <String>[];
    final missing = <String>[];
    for (final field in required) {
      final value = proposed[field];
      if (value == null || (value is String && value.trim().isEmpty)) {
        missing.add(field);
      }
    }

    if (missing.isNotEmpty) {
      return DraftValidationResult(
        severity: DraftValidationSeverity.error,
        messages: ['Campos obrigatórios faltando: ${missing.join(', ')}.'],
        missingFields: missing,
      );
    }

    final warnings = <String>[];
    if (proposed.length == 1) {
      warnings.add('Draft com poucos campos — revise antes de confirmar.');
    }

    if (warnings.isNotEmpty) {
      return DraftValidationResult(
        severity: DraftValidationSeverity.warning,
        messages: warnings,
      );
    }

    return const DraftValidationResult(
      severity: DraftValidationSeverity.ok,
      messages: ['Draft válido para pré-visualização.'],
    );
  }

  DraftType _inferType(DraftBuildRequest request) {
    final t = request.sourceText.toLowerCase();
    if (t.contains('cliente') || t.contains('client')) return DraftType.client;
    if (t.contains('produto') || t.contains('product')) {
      return DraftType.product;
    }
    if (t.contains('pacote') || t.contains('package')) {
      return DraftType.package;
    }
    if (t.contains('contrato') || t.contains('contract')) {
      return DraftType.contract;
    }
    if (t.contains('fornecedor') || t.contains('supplier')) {
      return DraftType.supplier;
    }
    if (t.contains('equipamento') || t.contains('equipment')) {
      return DraftType.equipment;
    }
    if (t.contains('agenda') || t.contains('schedule')) {
      return DraftType.agenda;
    }
    if (t.contains('evento') || t.contains('event')) return DraftType.event;
    return DraftType.event;
  }

  Map<String, Object?> _extractFields(String source, DraftType type) {
    final text = source.trim();
    if (text.isEmpty) return {};
    // Deterministic local extraction stubs — no NLP / no ERP write.
    return switch (type) {
      DraftType.client => {
        'name': _afterKeyword(text, const ['cliente', 'client']) ?? text,
      },
      DraftType.product => {
        'name': _afterKeyword(text, const ['produto', 'product']) ?? text,
        'sku': 'SKU-DRAFT',
      },
      DraftType.package => {
        'name': _afterKeyword(text, const ['pacote', 'package']) ?? text,
        'items': '[]',
      },
      DraftType.event => {
        'title': _afterKeyword(text, const ['evento', 'event']) ?? text,
        'date': 'TBD',
      },
      DraftType.contract => {
        'party': _afterKeyword(text, const ['contrato', 'contract']) ?? text,
        'startDate': 'TBD',
      },
      DraftType.supplier => {
        'name': _afterKeyword(text, const ['fornecedor', 'supplier']) ?? text,
      },
      DraftType.equipment => {
        'name': _afterKeyword(text, const ['equipamento', 'equipment']) ?? text,
        'category': 'geral',
      },
      DraftType.agenda => {
        'title': _afterKeyword(text, const ['agenda', 'schedule']) ?? text,
        'startAt': 'TBD',
      },
    };
  }

  String? _afterKeyword(String text, List<String> keys) {
    final lower = text.toLowerCase();
    for (final key in keys) {
      final idx = lower.indexOf(key);
      if (idx < 0) continue;
      final rest = text.substring(idx + key.length).trim();
      if (rest.startsWith(':') || rest.startsWith('-')) {
        final value = rest.substring(1).trim();
        if (value.isNotEmpty) {
          return value.split(RegExp(r'[.;\n]')).first.trim();
        }
      }
      final value = rest.split(RegExp(r'[.;\n]')).first.trim();
      if (value.isNotEmpty) return value;
    }
    return null;
  }
}
