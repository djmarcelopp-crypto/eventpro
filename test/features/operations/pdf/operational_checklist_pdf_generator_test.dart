import 'dart:typed_data';

import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/pdf/services/operational_checklist_pdf_generator_service.dart';
import 'package:eventpro/features/operations/pdf/utils/operational_checklist_pdf_filename_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../contracts/pdf/pdf_text_extractor.dart';
import '../fakes/fake_lot_checklist_item_repository.dart';
import '../fakes/fake_lot_equipment_item_repository.dart';
import '../fakes/fake_lot_movement_repository.dart';
import '../fakes/fake_lot_team_member_repository.dart';
import '../fakes/fake_lot_vehicle_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';

/// Testes de integração do PDF OPERACIONAL DO CHECKLIST (FASE 4).
///
/// Validam o fluxo Service → Repositories (fakes) → PDF real com fontes
/// embarcadas, e que a geração NUNCA modifica os dados do lote.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 8, 20, 12);

  Future<ContractPdfFonts> loadFonts() {
    return ContractPdfFontLoader.loadFromProjectFiles(
      serifPath: 'assets/fonts/PlayfairDisplay.ttf',
      regularPath: 'assets/fonts/Inter-Regular.ttf',
      semiBoldPath: 'assets/fonts/Inter-SemiBold.ttf',
    );
  }

  OperationalLot makeLot({
    String id = 'lot-1',
    String number = 'LOT-2026-0001',
    OperationalLotStatus status = OperationalLotStatus.preparing,
    String? eventName = 'Festa Corporativa Anual',
    String? clientName = 'Marcelo PP Produções',
    DateTime? eventDate,
    DateTime? eventEndDate,
    String? venueName = 'Espaço Garden',
    String? responsibleTeamMemberId,
    String? notes,
  }) {
    return OperationalLot(
      id: id,
      quoteId: 'quote-1',
      number: number,
      status: status,
      eventName: eventName,
      clientName: clientName,
      eventDate: eventDate ?? DateTime(2026, 9, 20),
      eventEndDate: eventEndDate,
      venueName: venueName,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );
  }

  LotEquipmentItem makeEquipment({
    String id = 'eq-1',
    String lotId = 'lot-1',
    String name = 'Midas M32',
    int planned = 2,
    int separated = 0,
    int checked = 0,
    int departed = 0,
    int returned = 0,
  }) {
    return LotEquipmentItem(
      id: id,
      lotId: lotId,
      equipmentId: 'equipment-$id',
      equipmentName: name,
      plannedQuantity: planned,
      separatedQuantity: separated,
      checkedQuantity: checked,
      departureQuantity: departed,
      returnQuantity: returned,
      createdAt: now,
      updatedAt: now,
    );
  }

  LotChecklistItem makeChecklist({
    String id = 'cl-1',
    String lotId = 'lot-1',
    String title = 'Conferir cabos de energia',
    LotChecklistCategory category = LotChecklistCategory.cables,
    int sortOrder = 1,
    bool isDone = false,
  }) {
    return LotChecklistItem(
      id: id,
      lotId: lotId,
      title: title,
      category: category,
      sortOrder: sortOrder,
      isDone: isDone,
      completedAt: isDone ? now : null,
      createdAt: now,
    );
  }

  LotTeamMember makeMember({
    String id = 'member-1',
    String lotId = 'lot-1',
    String teamMemberId = 'team-1',
    String name = 'João Souza',
    String roleName = 'Técnico de som',
    int dailyRate = 35000,
    int? rating = 4,
    bool isResponsible = false,
  }) {
    return LotTeamMember(
      id: id,
      lotId: lotId,
      teamMemberId: teamMemberId,
      roleId: 'role-1',
      name: name,
      roleName: roleName,
      dailyRate: dailyRate,
      professionalRating: rating,
      isResponsible: isResponsible,
      createdAt: now,
    );
  }

  LotVehicle makeVehicle({
    String id = 'vehicle-1',
    String lotId = 'lot-1',
    String vehicleId = 'veh-1',
    String plate = 'ABC1D23',
    String? driverTeamMemberId = 'team-1',
  }) {
    return LotVehicle(
      id: id,
      lotId: lotId,
      vehicleId: vehicleId,
      plate: plate,
      driverTeamMemberId: driverTeamMemberId,
      plannedDepartureAt: DateTime(2026, 9, 20, 14),
      plannedReturnAt: DateTime(2026, 9, 20, 23),
      createdAt: now,
      updatedAt: now,
    );
  }

  LotMovement makeMovement({
    String id = 'mov-1',
    String lotId = 'lot-1',
    LotMovementKind kind = LotMovementKind.departure,
    DateTime? occurredAt,
    String? lotVehicleId = 'vehicle-1',
    String? responsibleTeamMemberId = 'team-1',
    String? notes,
  }) {
    return LotMovement(
      id: id,
      lotId: lotId,
      kind: kind,
      occurredAt: occurredAt ?? DateTime(2026, 9, 20, 14, 30),
      lotVehicleId: lotVehicleId,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
      createdAt: now,
    );
  }

  OperationalChecklistPdfGeneratorService buildService({
    required FakeOperationalLotRepository lotRepository,
    required FakeLotEquipmentItemRepository equipmentRepository,
    required FakeLotChecklistItemRepository checklistRepository,
    required FakeLotTeamMemberRepository teamRepository,
    required FakeLotVehicleRepository vehicleRepository,
    required FakeLotMovementRepository movementRepository,
  }) {
    return OperationalChecklistPdfGeneratorService(
      lotRepository: lotRepository,
      equipmentItemRepository: equipmentRepository,
      checklistItemRepository: checklistRepository,
      teamMemberRepository: teamRepository,
      vehicleRepository: vehicleRepository,
      movementRepository: movementRepository,
      fontLoader: loadFonts,
      logoLoader: () async => null,
    );
  }

  String compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

  /// Divide o texto extraído em páginas usando o header repetido em cada
  /// página ("CHECKLIST OPERACIONAL LOT-... OPPER PRO ...").
  List<String> pageTexts(Uint8List bytes) {
    final text = compact(extractPdfText(bytes));
    final parts = text.split(
      RegExp(r'CHECKLISTOPERACIONALLOT-\d{4}-\d{4}PPXONE'),
    );
    return parts.where((part) => part.isNotEmpty).toList();
  }

  int pageCount(Uint8List bytes) {
    final matches = RegExp(
      r'Página(\d+)de(\d+)',
    ).allMatches(compact(extractPdfText(bytes)));
    if (matches.isEmpty) return 1;
    return matches.map((m) => int.parse(m.group(2)!)).first;
  }

  group('OperationalChecklistPdfGeneratorService — dados completos', () {
    test('gera PDF com todos os dados reais do lote', () async {
      final lotRepository = FakeOperationalLotRepository(
        initialLots: [makeLot(responsibleTeamMemberId: 'team-1')],
      );
      final equipmentRepository = FakeLotEquipmentItemRepository(
        initialItems: [makeEquipment(separated: 2, checked: 1, departed: 1)],
      );
      final checklistRepository = FakeLotChecklistItemRepository(
        initialItems: [
          makeChecklist(
            id: 'cl-1',
            title: 'Conferir cabos de energia',
            category: LotChecklistCategory.cables,
            sortOrder: 1,
            isDone: true,
          ),
          makeChecklist(
            id: 'cl-2',
            title: 'Testar microphones sem fio',
            category: LotChecklistCategory.equipment,
            sortOrder: 2,
            isDone: false,
          ),
        ],
      );
      final teamRepository = FakeLotTeamMemberRepository(
        initialItems: [makeMember()],
      );
      final vehicleRepository = FakeLotVehicleRepository(
        initialItems: [makeVehicle()],
      );
      final movementRepository = FakeLotMovementRepository(
        initialItems: [
          makeMovement(
            kind: LotMovementKind.departure,
            notes: 'Saída completa',
          ),
        ],
      );

      final service = buildService(
        lotRepository: lotRepository,
        equipmentRepository: equipmentRepository,
        checklistRepository: checklistRepository,
        teamRepository: teamRepository,
        vehicleRepository: vehicleRepository,
        movementRepository: movementRepository,
      );

      final result = await service.generate('lot-1');

      expect(result.isSuccess, isTrue);
      expect(result.bytes, isNotNull);
      expect(result.bytes!.length, greaterThan(1000));
      expect(result.filename, 'CHECKLIST_LOT-2026-0001.pdf');

      final text = extractPdfText(result.bytes!);
      final c = compact(text);

      // Identificação.
      expect(c, contains('CHECKLISTOPERACIONAL'));
      expect(c, contains('LOT-2026-0001'));
      expect(c, contains('FestaCorporativaAnual'));
      expect(c, contains('MarceloPPProduções'));
      expect(c, contains('20/09/2026'));
      expect(c, contains('EspaçoGarden'));
      expect(c, contains('JoãoSouza'));
      expect(c, contains('EMPREPARAÇÃO'));

      // Resumo operacional.
      expect(c, contains('EQUIPAMENTOS'));
      expect(c, contains('1/1'));

      // Equipamentos.
      expect(c, contains('MidasM32'));

      // Checklist com marcadores.
      expect(c, contains('Conferircabosdeenergia'));
      expect(c, contains('Testarmicrophonessemfio'));
      expect(c, contains('✓'));
      expect(c, contains('□'));

      // Equipe.
      expect(c, contains('Técnicodesom'));
      expect(c, contains(r'R$350,00'));

      // Veículo.
      expect(c, contains('ABC1D23'));

      // Movimentação.
      expect(c, contains('SAÍDA'));
      expect(c, contains('20/09/202614:30'));

      // Pendências reais.
      expect(c, contains('PENDÊNCIASOPERACIONAIS'));
      expect(c, contains('conferênciapendente'));

      // Assinatura e observações.
      expect(c, contains('RESPONSÁVELPELASEPARAÇÃO'));
      expect(c, contains('RESPONSÁVELPELACONFERÊNCIA'));
      expect(c, contains('OBSERVAÇÕESOPERACIONAIS'));

      // Rodapé.
      expect(c, matches(RegExp(r'Página1de\d+')));
    });
  });

  group('OperationalChecklistPdfGeneratorService — cenários', () {
    test('lote sem equipamentos gera seção vazia honesta', () async {
      final service = buildService(
        lotRepository: FakeOperationalLotRepository(initialLots: [makeLot()]),
        equipmentRepository: FakeLotEquipmentItemRepository(),
        checklistRepository: FakeLotChecklistItemRepository(),
        teamRepository: FakeLotTeamMemberRepository(),
        vehicleRepository: FakeLotVehicleRepository(),
        movementRepository: FakeLotMovementRepository(),
      );

      final result = await service.generate('lot-1');

      expect(result.isSuccess, isTrue);
      final text = extractPdfText(result.bytes!);
      expect(compact(text), contains('Nenhumequipamentoregistradonestelote'));
      expect(
        compact(text),
        contains('Nenhumitemdechecklistregistradonestelote'),
      );
    });

    test(
      'sem pendências exibe mensagem neutra SEM PENDÊNCIAS REGISTRADAS',
      () async {
        final service = buildService(
          lotRepository: FakeOperationalLotRepository(
            initialLots: [makeLot(status: OperationalLotStatus.ready)],
          ),
          equipmentRepository: FakeLotEquipmentItemRepository(
            initialItems: [
              makeEquipment(separated: 2, checked: 2, departed: 2, returned: 2),
            ],
          ),
          checklistRepository: FakeLotChecklistItemRepository(
            initialItems: [makeChecklist(isDone: true)],
          ),
          teamRepository: FakeLotTeamMemberRepository(),
          vehicleRepository: FakeLotVehicleRepository(),
          movementRepository: FakeLotMovementRepository(),
        );

        final result = await service.generate('lot-1');

        expect(result.isSuccess, isTrue);
        final text = extractPdfText(result.bytes!);
        final c = compact(text);
        expect(c, contains('1de1itensconcluídos'));
        expect(c, contains('SEMPENDÊNCIASREGISTRADAS'));
        // A mensagem é neutra: NÃO afirma que a operação está pronta.
        expect(c, isNot(contains('OPERAÇÃOPRONTA')));
      },
    );

    test(
      'lote planejado sem dados usa mensagem neutra de pendências',
      () async {
        final service = buildService(
          lotRepository: FakeOperationalLotRepository(
            initialLots: [makeLot(status: OperationalLotStatus.planned)],
          ),
          equipmentRepository: FakeLotEquipmentItemRepository(),
          checklistRepository: FakeLotChecklistItemRepository(),
          teamRepository: FakeLotTeamMemberRepository(),
          vehicleRepository: FakeLotVehicleRepository(),
          movementRepository: FakeLotMovementRepository(),
        );

        final result = await service.generate('lot-1');

        expect(result.isSuccess, isTrue);
        final text = extractPdfText(result.bytes!);
        final c = compact(text);
        expect(c, contains('SEMPENDÊNCIASREGISTRADAS'));
        expect(c, isNot(contains('OPERAÇÃOPRONTA')));
      },
    );

    test('veículo sem saída registrada entra nas pendências', () async {
      final service = buildService(
        lotRepository: FakeOperationalLotRepository(
          initialLots: [makeLot(status: OperationalLotStatus.ready)],
        ),
        equipmentRepository: FakeLotEquipmentItemRepository(),
        checklistRepository: FakeLotChecklistItemRepository(),
        teamRepository: FakeLotTeamMemberRepository(),
        vehicleRepository: FakeLotVehicleRepository(
          initialItems: [makeVehicle()],
        ),
        movementRepository: FakeLotMovementRepository(),
      );

      final result = await service.generate('lot-1');

      expect(result.isSuccess, isTrue);
      final text = extractPdfText(result.bytes!);
      expect(compact(text), contains('saídanãoregistrada'));
    });

    test('caracteres especiais são preservados no texto do PDF', () async {
      final service = buildService(
        lotRepository: FakeOperationalLotRepository(
          initialLots: [
            makeLot(
              eventName: 'Confraternização Ação & Som — Edição 2026',
              clientName: 'Ruação & Cia. Ltda',
              venueName: 'Aeroporto — Hangar 3',
            ),
          ],
        ),
        equipmentRepository: FakeLotEquipmentItemRepository(
          initialItems: [
            makeEquipment(name: 'Mesa de som 32 canais (Café & Teatro)'),
          ],
        ),
        checklistRepository: FakeLotChecklistItemRepository(),
        teamRepository: FakeLotTeamMemberRepository(),
        vehicleRepository: FakeLotVehicleRepository(),
        movementRepository: FakeLotMovementRepository(),
      );

      final result = await service.generate('lot-1');

      expect(result.isSuccess, isTrue);
      final text = extractPdfText(result.bytes!);
      final c = compact(text);
      expect(c, contains('ConfraternizaçãoAção&Som'));
      expect(c, contains('Ruação&Cia.Ltda'));
      expect(c, contains('Hangar3'));
      expect(c, contains('Café&Teatro'));
    });

    test('movimentação mostra chegada e retorno com data/hora', () async {
      final service = buildService(
        lotRepository: FakeOperationalLotRepository(
          initialLots: [makeLot(status: OperationalLotStatus.inOperation)],
        ),
        equipmentRepository: FakeLotEquipmentItemRepository(),
        checklistRepository: FakeLotChecklistItemRepository(),
        teamRepository: FakeLotTeamMemberRepository(
          initialItems: [makeMember()],
        ),
        vehicleRepository: FakeLotVehicleRepository(
          initialItems: [makeVehicle()],
        ),
        movementRepository: FakeLotMovementRepository(
          initialItems: [
            makeMovement(
              id: 'mov-1',
              kind: LotMovementKind.departure,
              notes: 'Saída completa',
            ),
            makeMovement(
              id: 'mov-2',
              kind: LotMovementKind.arrival,
              occurredAt: DateTime(2026, 9, 20, 15, 0),
              notes: 'Chegada ao local',
            ),
            makeMovement(
              id: 'mov-3',
              kind: LotMovementKind.returning,
              occurredAt: DateTime(2026, 9, 20, 22, 45),
              notes: 'Retorno sem avarias',
            ),
          ],
        ),
      );

      final result = await service.generate('lot-1');

      expect(result.isSuccess, isTrue);
      final text = extractPdfText(result.bytes!);
      final c = compact(text);
      expect(c, contains('SAÍDA'));
      expect(c, contains('CHEGADA'));
      expect(c, contains('RETORNO'));
      expect(c, contains('Chegadaaolocal'));
      expect(c, contains('Retornosemavarias'));
      expect(c, contains('22:45'));
    });

    test('lote inexistente retorna falha', () async {
      final service = buildService(
        lotRepository: FakeOperationalLotRepository(),
        equipmentRepository: FakeLotEquipmentItemRepository(),
        checklistRepository: FakeLotChecklistItemRepository(),
        teamRepository: FakeLotTeamMemberRepository(),
        vehicleRepository: FakeLotVehicleRepository(),
        movementRepository: FakeLotMovementRepository(),
      );

      final result = await service.generate('missing');

      expect(result.isSuccess, isFalse);
      expect(result.bytes, isNull);
      expect(result.errorMessage, contains('não encontrado'));
    });

    test('muitos equipamentos geram documento com múltiplas páginas', () async {
      final equipment = <LotEquipmentItem>[
        for (var i = 0; i < 120; i++)
          makeEquipment(
            id: 'eq-$i',
            name: 'Equipamento de palco número $i',
            planned: 1,
            separated: 1,
          ),
      ];
      final checklist = <LotChecklistItem>[
        for (var i = 0; i < 60; i++)
          makeChecklist(
            id: 'cl-$i',
            title: 'Item de conferência $i do evento',
            category: LotChecklistCategory.equipment,
            sortOrder: i,
            isDone: i.isEven,
          ),
      ];

      final service = buildService(
        lotRepository: FakeOperationalLotRepository(initialLots: [makeLot()]),
        equipmentRepository: FakeLotEquipmentItemRepository(
          initialItems: equipment,
        ),
        checklistRepository: FakeLotChecklistItemRepository(
          initialItems: checklist,
        ),
        teamRepository: FakeLotTeamMemberRepository(),
        vehicleRepository: FakeLotVehicleRepository(),
        movementRepository: FakeLotMovementRepository(),
      );

      final result = await service.generate('lot-1');

      expect(result.isSuccess, isTrue);
      final text = extractPdfText(result.bytes!);
      final pageMatches = RegExp(r'Página\d+de\d+').allMatches(compact(text));
      // O rodapé aparece em cada página; mais de uma ocorrência ⇒ 2+ páginas.
      expect(pageMatches.length, greaterThan(1));
    });
  });

  group('PAGINAÇÃO INTELIGENTE — AJUSTE 1', () {
    test(
      'lote vazio: ASSINATURAS e OBSERVAÇÕES ficam juntas na última página',
      () async {
        final service = buildService(
          lotRepository: FakeOperationalLotRepository(
            initialLots: [makeLot(status: OperationalLotStatus.planned)],
          ),
          equipmentRepository: FakeLotEquipmentItemRepository(),
          checklistRepository: FakeLotChecklistItemRepository(),
          teamRepository: FakeLotTeamMemberRepository(),
          vehicleRepository: FakeLotVehicleRepository(),
          movementRepository: FakeLotMovementRepository(),
        );

        final result = await service.generate('lot-1');
        expect(result.isSuccess, isTrue);

        final pages = pageTexts(result.bytes!);
        expect(pages.length, greaterThanOrEqualTo(1));

        // A última página contém as duas seções — nunca OBSERVAÇÕES órfãs.
        expect(pages.last, contains('ASSINATURAS'));
        expect(pages.last, contains('OBSERVAÇÕESOPERACIONAIS'));
        // A página anterior (se existir) não inicia OBSERVAÇÕES sozinha.
        if (pages.length > 1) {
          expect(
            pages[pages.length - 2],
            isNot(contains('OBSERVAÇÕESOPERACIONAIS')),
          );
        }
        // Mensagem neutra (AJUSTE 2) está presente.
        expect(pages.first, contains('SEMPENDÊNCIASREGISTRADAS'));
      },
    );

    test(
      'lote completo: bloco final junto e todas as seções preservadas',
      () async {
        final service = buildService(
          lotRepository: FakeOperationalLotRepository(
            initialLots: [makeLot(responsibleTeamMemberId: 'team-1')],
          ),
          equipmentRepository: FakeLotEquipmentItemRepository(
            initialItems: [
              makeEquipment(separated: 2, checked: 1, departed: 1),
            ],
          ),
          checklistRepository: FakeLotChecklistItemRepository(
            initialItems: [
              makeChecklist(isDone: true),
              makeChecklist(
                id: 'cl-2',
                title: 'Testar microfones sem fio',
                category: LotChecklistCategory.equipment,
                sortOrder: 2,
                isDone: false,
              ),
            ],
          ),
          teamRepository: FakeLotTeamMemberRepository(
            initialItems: [makeMember()],
          ),
          vehicleRepository: FakeLotVehicleRepository(
            initialItems: [makeVehicle()],
          ),
          movementRepository: FakeLotMovementRepository(
            initialItems: [
              makeMovement(
                kind: LotMovementKind.departure,
                notes: 'Saída completa',
              ),
            ],
          ),
        );

        final result = await service.generate('lot-1');
        expect(result.isSuccess, isTrue);

        final pages = pageTexts(result.bytes!);
        expect(pages.last, contains('ASSINATURAS'));
        expect(pages.last, contains('OBSERVAÇÕESOPERACIONAIS'));
        if (pages.length > 1) {
          expect(
            pages[pages.length - 2],
            isNot(contains('OBSERVAÇÕESOPERACIONAIS')),
          );
        }

        final c = compact(extractPdfText(result.bytes!));
        for (final section in [
          'CHECKLISTOPERACIONAL',
          'IDENTIFICAÇÃODOLOTE',
          'RESUMOOPERACIONAL',
          'EQUIPAMENTOSPARASEPARAÇÃO',
          'PENDÊNCIASOPERACIONAIS',
          'MOVIMENTAÇÃOOPERACIONAL',
        ]) {
          expect(c, contains(section));
        }
      },
    );

    test(
      'lote grande: quebra corretamente e numera todas as páginas',
      () async {
        final equipment = <LotEquipmentItem>[
          for (var i = 0; i < 120; i++)
            makeEquipment(
              id: 'eq-$i',
              name: 'Equipamento de palco número $i',
              planned: 1,
              separated: 1,
            ),
        ];
        final checklist = <LotChecklistItem>[
          for (var i = 0; i < 60; i++)
            makeChecklist(
              id: 'cl-$i',
              title: 'Item de conferência $i do evento',
              category: LotChecklistCategory.equipment,
              sortOrder: i,
              isDone: i.isEven,
            ),
        ];

        final service = buildService(
          lotRepository: FakeOperationalLotRepository(initialLots: [makeLot()]),
          equipmentRepository: FakeLotEquipmentItemRepository(
            initialItems: equipment,
          ),
          checklistRepository: FakeLotChecklistItemRepository(
            initialItems: checklist,
          ),
          teamRepository: FakeLotTeamMemberRepository(),
          vehicleRepository: FakeLotVehicleRepository(),
          movementRepository: FakeLotMovementRepository(),
        );

        final result = await service.generate('lot-1');
        expect(result.isSuccess, isTrue);

        final text = compact(extractPdfText(result.bytes!));
        final total = pageCount(result.bytes!);
        expect(total, greaterThan(1));

        // Uma ocorrência de rodapé por página, numerada de 1 até o total.
        final footers = RegExp(r'Página(\d+)de(\d+)').allMatches(text).toList();
        expect(footers, hasLength(total));
        expect(footers.first.group(1), '1');
        expect(footers.last.group(1), '$total');
        expect(footers.every((m) => m.group(2) == '$total'), isTrue);

        // Bloco final íntegro na última página.
        final pages = pageTexts(result.bytes!);
        expect(pages.last, contains('ASSINATURAS'));
        expect(pages.last, contains('OBSERVAÇÕESOPERACIONAIS'));
      },
    );
  });

  group('OperationalChecklistPdfFilenameBuilder — nome do arquivo', () {
    test('gera nome profissional a partir do número do lote', () {
      expect(
        OperationalChecklistPdfFilenameBuilder.build('LOT-2026-0001'),
        'CHECKLIST_LOT-2026-0001.pdf',
      );
    });

    test('sanitiza caracteres inválidos de sistema de arquivo', () {
      expect(
        OperationalChecklistPdfFilenameBuilder.build('LOT:2026/0001?*'),
        'CHECKLIST_LOT 2026 0001.pdf',
      );
      expect(
        OperationalChecklistPdfFilenameBuilder.build('  LOT-2026-0001  '),
        'CHECKLIST_LOT-2026-0001.pdf',
      );
    });

    test('número vazio cai no fallback LOTE', () {
      expect(
        OperationalChecklistPdfFilenameBuilder.build('   '),
        'CHECKLIST_LOTE.pdf',
      );
    });
  });

  group('OperationalChecklistPdfGeneratorService — não altera dados', () {
    test('gerar o PDF não modifica lote, checklist, equipamentos, equipe, '
        'veículos ou movimentos', () async {
      final lot = makeLot(responsibleTeamMemberId: 'team-1');
      final equipment = makeEquipment(separated: 1);
      final checklist = makeChecklist(isDone: true);
      final member = makeMember();
      final vehicle = makeVehicle();
      final movement = makeMovement();

      final lotRepository = FakeOperationalLotRepository(initialLots: [lot]);
      final equipmentRepository = FakeLotEquipmentItemRepository(
        initialItems: [equipment],
      );
      final checklistRepository = FakeLotChecklistItemRepository(
        initialItems: [checklist],
      );
      final teamRepository = FakeLotTeamMemberRepository(
        initialItems: [member],
      );
      final vehicleRepository = FakeLotVehicleRepository(
        initialItems: [vehicle],
      );
      final movementRepository = FakeLotMovementRepository(
        initialItems: [movement],
      );

      final service = buildService(
        lotRepository: lotRepository,
        equipmentRepository: equipmentRepository,
        checklistRepository: checklistRepository,
        teamRepository: teamRepository,
        vehicleRepository: vehicleRepository,
        movementRepository: movementRepository,
      );

      final result = await service.generate('lot-1');
      expect(result.isSuccess, isTrue);

      // Nenhum repositório sofreu escrita: os dados continuam idênticos.
      final reloadedLot = await lotRepository.findById('lot-1');
      expect(reloadedLot, equals(lot));
      final reloadedEquipment = await equipmentRepository.listByLotId('lot-1');
      expect(reloadedEquipment, hasLength(1));
      expect(reloadedEquipment.single, equals(equipment));
      final reloadedChecklist = await checklistRepository.listByLotId('lot-1');
      expect(reloadedChecklist.single, equals(checklist));
      final reloadedTeam = await teamRepository.listByLotId('lot-1');
      expect(reloadedTeam.single, equals(member));
      final reloadedVehicles = await vehicleRepository.listByLotId('lot-1');
      expect(reloadedVehicles.single, equals(vehicle));
      final reloadedMovements = await movementRepository.listByLotId('lot-1');
      expect(reloadedMovements.single, equals(movement));
    });
  });

  // CP-2/v35 — a faixa multi-dia precisa chegar ao papel que a equipe leva para
  // a rua. Antes, um evento de 07 a 08/11 imprimia apenas 07/11.
  group('OperationalChecklistPdfGeneratorService — faixa multi-dia (v35)', () {
    Future<Uint8List> renderLot(OperationalLot lot) async {
      final service = buildService(
        lotRepository: FakeOperationalLotRepository(initialLots: [lot]),
        equipmentRepository: FakeLotEquipmentItemRepository(),
        checklistRepository: FakeLotChecklistItemRepository(),
        teamRepository: FakeLotTeamMemberRepository(),
        vehicleRepository: FakeLotVehicleRepository(),
        movementRepository: FakeLotMovementRepository(),
      );

      final result = await service.generate('lot-1');
      expect(result.isSuccess, isTrue);
      return result.bytes!;
    }

    test('imprime a faixa quando o evento termina em outro dia', () async {
      final bytes = await renderLot(
        makeLot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 8),
        ),
      );

      final c = compact(extractPdfText(bytes));
      expect(
        c,
        contains(compact('07/11/2026 a 08/11/2026')),
        reason: 'a duração do evento tem de estar legível no checklist',
      );
    });

    test('imprime uma única data em evento de um dia', () async {
      final bytes = await renderLot(
        makeLot(eventDate: DateTime(2026, 11, 7)),
      );

      final c = compact(extractPdfText(bytes));
      expect(c, contains('07/11/2026'));
      expect(
        c,
        isNot(contains('07/11/2026a')),
        reason:
            'sem data final não pode aparecer faixa: o PDF histórico de um dia '
            'tem de continuar idêntico',
      );
    });

    test('não imprime faixa quando a data final é o mesmo dia', () async {
      final bytes = await renderLot(
        makeLot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 7, 23, 30),
        ),
      );

      final c = compact(extractPdfText(bytes));
      expect(c, contains('07/11/2026'));
      expect(c, isNot(contains('07/11/2026a')));
    });

    test('imprime a faixa de três dias', () async {
      final bytes = await renderLot(
        makeLot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 9),
        ),
      );

      final c = compact(extractPdfText(bytes));
      expect(c, contains(compact('07/11/2026 a 09/11/2026')));
    });
  });
}
