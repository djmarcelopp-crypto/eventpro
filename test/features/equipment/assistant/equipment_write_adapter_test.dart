import 'package:eventpro/features/equipment/assistant/equipment_write_adapter.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_category.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/utils/equipment_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_equipment_category_repository.dart';
import '../fakes/fake_equipment_repository.dart';

Equipment _item({
  String id = 'e1',
  String name = 'Caixa de Som',
  int totalQuantity = 4,
  EquipmentStatus status = EquipmentStatus.available,
}) => Equipment(
  id: id,
  name: name,
  categoryId: 'cat-audio',
  totalQuantity: totalQuantity,
  status: status,
  createdAt: DateTime(2026, 10, 5),
  updatedAt: DateTime(2026, 10, 5),
);

void main() {
  group('FASE 3 — update_equipment (status/quantidade com read-back)', () {
    late FakeEquipmentRepository equipment;
    late FakeEquipmentCategoryRepository categories;
    late EquipmentService service;

    EquipmentUpdateWritePort buildPort() => EquipmentUpdateWritePort(
      readAll: equipment.listAll,
      readById: equipment.findById,
      update: service.update,
    );

    setUp(() {
      equipment = FakeEquipmentRepository(initialEquipment: [_item()]);
      categories = FakeEquipmentCategoryRepository(
        initialCategories: [
          EquipmentCategory(
            id: 'cat-audio',
            name: 'Som',
            createdAt: DateTime(2026, 1, 1),
            updatedAt: DateTime(2026, 1, 1),
          ),
        ],
      );
      service = EquipmentService(
        equipmentRepository: equipment,
        categoryRepository: categories,
      );
    });

    test('prepare mostra a mudança e NÃO grava', () async {
      final port = buildPort();

      final preparation = await port.prepare({
        'equipmentNameContains': 'Caixa de Som',
        'status': 'maintenance',
      });

      expect(preparation.canProceed, isTrue);
      expect(preparation.preview!.operation, 'update_equipment');
      expect(preparation.preview!.module, 'equipment');
      expect(preparation.preview!.targetId, 'e1');
      expect(preparation.preview!.changes.single, contains('Manutenção'));
      expect((await equipment.findById('e1'))!.status, EquipmentStatus.available);
    });

    test('status inválido não prossegue', () async {
      final port = buildPort();

      final preparation = await port.prepare({
        'equipmentNameContains': 'Caixa de Som',
        'status': 'voando',
      });

      expect(preparation.canProceed, isFalse);
      expect(preparation.missingSlots, contains('status'));
    });

    test('quantidade zero é bloqueada', () async {
      final port = buildPort();

      final preparation = await port.prepare({
        'equipmentNameContains': 'Caixa de Som',
        'totalQuantity': 0,
      });

      expect(preparation.canProceed, isFalse);
    });

    test('equipamento inexistente é bloqueado', () async {
      final port = buildPort();

      final preparation = await port.prepare({
        'equipmentNameContains': 'Máquina de Fumaça',
        'status': 'reserved',
      });

      expect(preparation.canProceed, isFalse);
    });

    test('execute altera de verdade e confirma pelo read-back', () async {
      final port = buildPort();

      final outcome = await port.execute({
        'equipmentNameContains': 'Caixa de Som',
        'status': 'maintenance',
        'totalQuantity': 2,
      });

      expect(outcome.verified, isTrue);
      expect(outcome.recordId, 'e1');
      expect(outcome.data!['status'], 'maintenance');
      expect(outcome.data!['totalQuantity'], 2);
      final persisted = await equipment.findById('e1');
      expect(persisted!.status, EquipmentStatus.maintenance);
      expect(persisted.totalQuantity, 2);
    });

    test('read-back divergente NÃO vira sucesso', () async {
      final port = EquipmentUpdateWritePort(
        readAll: equipment.listAll,
        readById: equipment.findById,
        // Aprova sem aplicar, simulando banco que "aceitou" mas não mudou.
        update: (_) async => service.update(_item()),
      );

      final outcome = await port.execute({
        'equipmentNameContains': 'Caixa de Som',
        'status': 'maintenance',
      });

      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isFalse);
    });

    test('falha do serviço de domínio não vira sucesso', () async {
      equipment.shouldFailOnNextOperation = true;
      final port = buildPort();

      final outcome = await port.execute({
        'equipmentNameContains': 'Caixa de Som',
        'status': 'reserved',
      });

      expect(outcome.succeeded, isFalse);
      expect(outcome.verified, isFalse);
    });
  });
}
