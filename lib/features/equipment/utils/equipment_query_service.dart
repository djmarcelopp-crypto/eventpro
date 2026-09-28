import '../data/repositories/equipment_category_repository.dart';
import '../data/repositories/equipment_repository.dart';
import '../../assistant/utils/assistant_text_normalizer.dart';
import '../models/equipment.dart';
import '../models/equipment_availability.dart';
import '../models/equipment_category.dart';
import '../models/equipment_status.dart';
import 'equipment_availability_service.dart';

/// One allowlisted equipment read row for the assistant stack.
///
/// Only fields that may reach the LLM live here — never ERP ids, photo
/// references, internal timestamps or administrative data.
class EquipmentQueryItem {
  const EquipmentQueryItem({
    required this.equipment,
    this.categoryName,
    this.availability,
  });

  final Equipment equipment;

  /// Resolved category display name (from [EquipmentCategory.name]) when the
  /// category repository is available and the category exists.
  final String? categoryName;

  /// Dynamic availability snapshot (peak concurrent quote demand vs stock).
  /// `null` when availability calculation was not requested.
  final EquipmentAvailability? availability;

  bool get isInMaintenance => equipment.isInMaintenance;
  bool get isAvailable => equipment.isAvailable;

  String get displayName => equipment.name;

  /// Optional public-ish code: barcode first, then serial number.
  String? get code {
    final barcode = equipment.barcode?.trim();
    if (barcode != null && barcode.isNotEmpty) return barcode;
    final serial = equipment.serialNumber?.trim();
    if (serial != null && serial.isNotEmpty) return serial;
    return null;
  }
}

/// Read-only equipment page — deterministic and bounded.
class EquipmentQueryPage {
  const EquipmentQueryPage({
    required this.items,
    required this.totalMatched,
    required this.scannedCount,
    required this.scanCapped,
  });

  final List<EquipmentQueryItem> items;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
}

/// Read-only structured equipment queries for the assistant adapter.
///
/// Receives structured filters, queries only [EquipmentRepository] (plus the
/// category and dynamic availability services), returns deterministic pages
/// and never produces conversational text. No DeepSeek dependency.
class EquipmentQueryService {
  EquipmentQueryService({
    required EquipmentRepository equipmentRepository,
    EquipmentCategoryRepository? categoryRepository,
    EquipmentAvailabilityService? availabilityService,
    this.maxScan = defaultMaxScan,
  }) : _equipmentRepository = equipmentRepository,
       _categoryRepository = categoryRepository,
       _availabilityService = availabilityService;

  static const int defaultMaxScan = 500;

  final EquipmentRepository _equipmentRepository;
  final EquipmentCategoryRepository? _categoryRepository;
  final EquipmentAvailabilityService? _availabilityService;
  final int maxScan;

  Future<EquipmentQueryPage> query({
    EquipmentStatus? status,
    Set<EquipmentStatus>? statuses,
    String? searchTerm,
    int offset = 0,
    int limit = 10,
    bool includeAvailability = true,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 1 ? 1 : limit;

    final all = await _equipmentRepository.listAll();
    final scanCapped = all.length > maxScan;
    final scan = scanCapped ? all.take(maxScan).toList(growable: false) : all;

    final matched = scan
        .where(
          (item) => _matches(
            item,
            status: status,
            statuses: statuses,
            searchTerm: searchTerm,
          ),
        )
        .toList(growable: false);
    _sortByName(matched);

    final totalMatched = matched.length;
    final page = matched
        .skip(safeOffset)
        .take(safeLimit)
        .toList(growable: false);

    final categoryNames = await _loadCategoryNames();
    final availabilityById = includeAvailability && _availabilityService != null
        ? await _loadAvailabilityById()
        : const <String, EquipmentAvailability>{};

    final items = [
      for (final equipment in page)
        EquipmentQueryItem(
          equipment: equipment,
          categoryName: categoryNames[equipment.categoryId],
          availability: availabilityById[equipment.id],
        ),
    ];

    return EquipmentQueryPage(
      items: items,
      totalMatched: totalMatched,
      scannedCount: scan.length,
      scanCapped: scanCapped,
    );
  }

  Future<Map<String, String>> _loadCategoryNames() async {
    final repository = _categoryRepository;
    if (repository == null) return const {};
    final categories = await repository.listAll();
    return {for (final category in categories) category.id: category.name};
  }

  Future<Map<String, EquipmentAvailability>> _loadAvailabilityById() async {
    final service = _availabilityService;
    if (service == null) return const {};
    final availability = await service.listAll();
    return {for (final item in availability) item.equipmentId: item};
  }

  static bool _matches(
    Equipment equipment, {
    EquipmentStatus? status,
    Set<EquipmentStatus>? statuses,
    String? searchTerm,
  }) {
    if (status != null && equipment.status != status) {
      return false;
    }
    if (statuses != null &&
        statuses.isNotEmpty &&
        !statuses.contains(equipment.status)) {
      return false;
    }
    final needle = searchTerm == null
        ? null
        : AssistantTextNormalizer.fold(searchTerm).trim();
    if (needle == null || needle.isEmpty) return true;
    final name = AssistantTextNormalizer.fold(equipment.name);
    if (name.contains(needle)) return true;
    final serial = equipment.serialNumber == null
        ? null
        : AssistantTextNormalizer.fold(equipment.serialNumber!).trim();
    if (serial != null && serial.isNotEmpty && serial.contains(needle)) {
      return true;
    }
    final barcode = equipment.barcode == null
        ? null
        : AssistantTextNormalizer.fold(equipment.barcode!).trim();
    if (barcode != null && barcode.isNotEmpty && barcode.contains(needle)) {
      return true;
    }
    return false;
  }

  static void _sortByName(List<Equipment> items) {
    items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
}
