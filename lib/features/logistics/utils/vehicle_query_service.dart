import '../../assistant/utils/assistant_text_normalizer.dart';
import '../data/repositories/vehicle_repository.dart';
import '../data/repositories/vehicle_type_repository.dart';
import '../models/vehicle.dart';
import '../models/vehicle_status.dart';

/// One allowlisted vehicle read row for the assistant stack.
///
/// Only fields that may reach the LLM live here — never the ERP id, the raw
/// `vehicleTypeId` or internal administrative notes.
class VehicleQueryItem {
  const VehicleQueryItem({required this.vehicle, this.typeName});

  final Vehicle vehicle;

  /// Resolved vehicle-type display name (from [VehicleType.name]) when the type
  /// repository is available and the type exists.
  final String? typeName;

  String get displayName => vehicle.plate;
}

/// Read-only vehicle page — deterministic and bounded.
class VehicleQueryPage {
  const VehicleQueryPage({
    required this.items,
    required this.totalMatched,
    required this.scannedCount,
    required this.scanCapped,
  });

  final List<VehicleQueryItem> items;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
}

/// Read-only structured fleet queries for the assistant adapter.
///
/// Mirrors `EquipmentQueryService`. Uses [VehicleRepository] **read** methods
/// only — never `insert`, `update` or `delete`, and never the Drift DAO
/// directly. List operations reuse [listAll] with mandatory pagination and an
/// explicit hard scan cap.
///
/// CP-5 is read-only: the absence of write methods here is deliberate, not an
/// omission. The assistant never registers a vehicle, changes its status or
/// assigns it to a quote.
class VehicleQueryService {
  VehicleQueryService({
    required VehicleRepository vehicleRepository,
    VehicleTypeRepository? typeRepository,
    this.maxScan = defaultMaxScan,
  }) : _vehicleRepository = vehicleRepository,
       _typeRepository = typeRepository;

  static const int defaultMaxScan = 500;

  final VehicleRepository _vehicleRepository;
  final VehicleTypeRepository? _typeRepository;
  final int maxScan;

  Future<Vehicle?> findById(String id) => _vehicleRepository.findById(id);

  /// Filtered, sorted, paginated vehicle page.
  Future<VehicleQueryPage> query({
    VehicleStatus? status,
    Set<VehicleStatus>? statuses,
    String? plateContains,
    int offset = 0,
    int limit = 10,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 1 ? 1 : limit;

    final all = await _vehicleRepository.listAll();
    final scanCapped = all.length > maxScan;
    final scan = scanCapped ? all.take(maxScan).toList(growable: false) : all;

    final matched = scan
        .where(
          (vehicle) => _matches(
            vehicle,
            status: status,
            statuses: statuses,
            plateContains: plateContains,
          ),
        )
        .toList(growable: false);
    _sortByPlate(matched);

    final page = matched.skip(safeOffset).take(safeLimit).toList(growable: false);
    final typeNames = await _loadTypeNames();

    final items = [
      for (final vehicle in page)
        VehicleQueryItem(
          vehicle: vehicle,
          typeName: typeNames[vehicle.vehicleTypeId],
        ),
    ];

    return VehicleQueryPage(
      items: items,
      totalMatched: matched.length,
      scannedCount: scan.length,
      scanCapped: scanCapped,
    );
  }

  Future<Map<String, String>> _loadTypeNames() async {
    final repository = _typeRepository;
    if (repository == null) return const {};
    final types = await repository.listAll();
    return {for (final type in types) type.id: type.name};
  }

  static bool _matches(
    Vehicle vehicle, {
    VehicleStatus? status,
    Set<VehicleStatus>? statuses,
    String? plateContains,
  }) {
    if (status != null && vehicle.status != status) {
      return false;
    }
    if (statuses != null &&
        statuses.isNotEmpty &&
        !statuses.contains(vehicle.status)) {
      return false;
    }
    final needle = plateContains == null
        ? null
        : AssistantTextNormalizer.fold(plateContains).trim();
    if (needle == null || needle.isEmpty) return true;
    final plate = AssistantTextNormalizer.fold(vehicle.plate);
    if (plate.contains(needle)) return true;
    final description = AssistantTextNormalizer.fold(vehicle.description).trim();
    return description.isNotEmpty && description.contains(needle);
  }

  static void _sortByPlate(List<Vehicle> items) {
    items.sort(
      (a, b) => a.plate.toLowerCase().compareTo(b.plate.toLowerCase()),
    );
  }
}
