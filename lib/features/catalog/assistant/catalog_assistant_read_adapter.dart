import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../catalog_item_type.dart';
import '../data/repositories/catalog_repository.dart';
import '../models/catalog_item.dart';

/// OMO-1 — Catálogo comercial lido pelo DJ PRO AI.
///
/// Existe porque o catálogo é a única fonte de **preço unitário** do ERP: o
/// estoque (`equipment`) guarda disponibilidade, nunca preço. Sem esta leitura o
/// agente montava orçamento às cegas e gravava R$ 0,00.
///
/// Filtros aceitos:
/// - `name` com `contains` (busca por nome, sem diferenciar acento/caixa);
/// - `type` com `eq` ou `in` (equipment, service, package);
/// - `active` com `eq` (`true`/`false`).
///
/// Somente leitura: não existe caminho de escrita neste adapter.
class CatalogAssistantReadAdapter implements AssistantReadAdapter {
  CatalogAssistantReadAdapter(
    this._repository, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now;

  final CatalogRepository _repository;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;

  /// Teto de itens lidos do repositório antes de filtrar.
  ///
  /// O repositório só oferece `listAll()`; sem teto, um catálogo grande viraria
  /// varredura ilimitada a cada pergunta do agente.
  static const int scanCap = 2000;

  @override
  String get name => 'CatalogAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.catalog;

  @override
  bool supports(AssistantReadQuery query) =>
      query.module == AssistantReadModules.catalog;

  @override
  Future<AssistantReadResult> execute(AssistantReadQuery query) async {
    final started = _clock();
    final pagination = query.pagination.clampToMax();
    final warnings = <String>[];

    final searchTerm = _filterValue(
      query.filters,
      'name',
      operators: const {'contains'},
    );
    final typeName = _filterValue(query.filters, 'type', operators: const {'eq'});
    final typeNames = _filterValue(
      query.filters,
      'type',
      operators: const {'in'},
    );
    final activeValue = _filterValue(
      query.filters,
      'active',
      operators: const {'eq'},
    );

    if (_hasWindowFilters(query.filters)) {
      warnings.add('Janela de datas ignorada para o módulo Catálogo');
    }

    final all = await _repository.listAll();
    if (all.length > scanCap) {
      warnings.add('Varredura limitada a $scanCap itens (listAll)');
    }
    final scanned = all.length > scanCap ? all.take(scanCap) : all;

    final types = _parseTypes(typeName, typeNames);
    final active = _parseActive(activeValue);
    final needle = _fold(searchTerm);

    final matched = <(int, CatalogItem)>[
      for (final item in scanned)
        if (_matchRank(item, types: types, active: active, needle: needle)
            case final rank when rank >= 0)
          (rank, item),
    ]..sort((a, b) {
        // Nome antes de descrição: um item cuja DESCRIÇÃO menciona o termo não
        // pode aparecer antes do item que se chama assim (buscar "moving head"
        // devolvia o box truss, cuja descrição cita moving head).
        final byRank = a.$1.compareTo(b.$1);
        return byRank != 0 ? byRank : _fold(a.$2.name).compareTo(_fold(b.$2.name));
      });

    final windowed = matched
        .skip(pagination.offset)
        .take(pagination.limit)
        .map((entry) => _toRecord(entry.$2))
        .toList(growable: false);
    final finished = _clock();

    return AssistantReadResult(
      queryId: query.id,
      module: module,
      records: windowed,
      metadata: AssistantReadMetadata(
        timestamp: finished.toUtc(),
        source: dataSource,
        appliedFilters: query.filters.where((f) => f.isValid).toList(),
        pagination: pagination,
        executionTimeMs: _elapsed(started, finished),
        totalMatched: matched.length,        warnings: warnings,
      ),
    );
  }

  /// Atributos allowlisted. Nunca expõe id interno, imagem nem timestamps.
  ///
  /// `priceCents` é o preço unitário **cadastrado**. Quando é zero, o item foi
  /// cadastrado sem preço comercial: o adapter publica `priceStatus: 'missing'`
  /// para o agente perguntar ao usuário em vez de assumir cortesia.
  AssistantReadRecord _toRecord(CatalogItem item) {
    final description = item.description?.trim();
    final priceCents = (item.price * 100).round();
    return AssistantReadRecord(
      id: item.id,
      displayName: item.name,
      attributes: {
        'name': item.name,
        'type': item.type.name,
        'isPackage': '${item.isPackage}',
        'category': item.category.name,
        'unit': item.unit,
        'priceCents': '$priceCents',
        'priceStatus': priceCents > 0 ? 'registered' : 'missing',
        'isActive': '${item.active}',
        if (item.isPackage) 'componentsCount': '${item.components.length}',
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
  }

  /// `0` = o termo está no nome, `1` = só na descrição, `-1` = não casa.
  ///
  /// A distinção existe para ordenar: quem se chama "moving head" vem antes de
  /// um item cuja descrição apenas menciona moving head.
  static int _matchRank(
    CatalogItem item, {
    required Set<CatalogItemType>? types,
    required bool? active,
    required String needle,
  }) {
    if (types != null && !types.contains(item.type)) return -1;
    if (active != null && item.active != active) return -1;
    if (needle.isEmpty) return 0;
    if (_fold(item.name).contains(needle)) return 0;
    return _fold(item.description ?? '').contains(needle) ? 1 : -1;
  }

  static Set<CatalogItemType>? _parseTypes(String? single, String? list) {
    final raw = <String>[
      ?single,
      if (list != null) ...list.split(','),
    ];
    final parsed = <CatalogItemType>{};
    for (final value in raw) {
      final folded = _fold(value);
      if (folded.isEmpty) continue;
      for (final type in CatalogItemType.values) {
        if (_fold(type.name) == folded) parsed.add(type);
      }
    }
    return parsed.isEmpty ? null : parsed;
  }

  static bool? _parseActive(String? value) {
    if (value == null) return null;
    return switch (_fold(value)) {
      'true' || 'sim' || 'ativos' || 'ativo' => true,
      'false' || 'nao' || 'inativos' || 'inativo' => false,
      _ => null,
    };
  }

  static String _fold(String? value) {
    if (value == null) return '';
    const withAccents = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
    const withoutAccents = 'aaaaaeeeeiiiiooooouuuucn';
    final buffer = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final index = withAccents.indexOf(char);
      buffer.write(index >= 0 ? withoutAccents[index] : char);
    }
    return buffer.toString().trim();
  }

  static String? _filterValue(
    List<AssistantReadFilter> filters,
    String field, {
    required Set<String> operators,
  }) {
    for (final filter in filters) {
      if (filter.field.trim().toLowerCase() != field) continue;
      if (!operators.contains(filter.operator.trim().toLowerCase())) continue;
      final value = filter.value.trim();
      if (value.isEmpty) return null;
      return value;
    }
    return null;
  }

  static bool _hasWindowFilters(List<AssistantReadFilter> filters) {
    for (final filter in filters) {
      final field = filter.field.trim().toLowerCase();
      if (field == 'from' || field == 'to') return true;
    }
    return false;
  }

  static int _elapsed(DateTime start, DateTime end) {
    final ms = end.difference(start).inMilliseconds;
    return ms < 0 ? 0 : ms;
  }
}
