import 'package:eventpro/features/equipment/widgets/equipment_pagination_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 700, child: child)),
    ),
  );
}

void main() {
  group('EquipmentPaginationBar', () {
    testWidgets('shows the counter and page numbers', (tester) async {
      await tester.pumpWidget(
        _wrap(
          EquipmentPaginationBar(
            page: 0,
            pageSize: 50,
            totalItems: 1248,
            totalPages: 25,
            onPrevious: () {},
            onNext: () {},
            onPageChanged: (_) {},
          ),
        ),
      );

      expect(find.text('1–50 de 1.248'), findsOneWidget);
      expect(find.text('‹ Anterior'), findsOneWidget);
      expect(find.text('Próxima ›'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('…'), findsOneWidget);
    });

    testWidgets('middle page shows ellipses on both edges', (tester) async {
      await tester.pumpWidget(
        _wrap(
          EquipmentPaginationBar(
            page: 12,
            pageSize: 50,
            totalItems: 1248,
            totalPages: 25,
            onPrevious: () {},
            onNext: () {},
            onPageChanged: (_) {},
          ),
        ),
      );

      expect(find.text('601–650 de 1.248'), findsOneWidget);
      expect(find.text('…'), findsNWidgets(2));
    });

    testWidgets('last page counter and disabled next', (tester) async {
      var nextCalls = 0;
      var prevCalls = 0;
      await tester.pumpWidget(
        _wrap(
          EquipmentPaginationBar(
            page: 24,
            pageSize: 50,
            totalItems: 1248,
            totalPages: 25,
            onPrevious: () => prevCalls++,
            onNext: () => nextCalls++,
            onPageChanged: (_) {},
          ),
        ),
      );

      expect(find.text('1.201–1.248 de 1.248'), findsOneWidget);

      await tester.tap(find.text('Próxima ›'));
      expect(nextCalls, 0);

      await tester.tap(find.text('‹ Anterior'));
      expect(prevCalls, 1);
    });

    testWidgets('first page disables previous', (tester) async {
      var prevCalls = 0;
      var nextCalls = 0;
      await tester.pumpWidget(
        _wrap(
          EquipmentPaginationBar(
            page: 0,
            pageSize: 50,
            totalItems: 1248,
            totalPages: 25,
            onPrevious: () => prevCalls++,
            onNext: () => nextCalls++,
            onPageChanged: (_) {},
          ),
        ),
      );

      await tester.tap(find.text('‹ Anterior'));
      expect(prevCalls, 0);

      await tester.tap(find.text('Próxima ›'));
      expect(nextCalls, 1);
    });

    testWidgets('single page renders without nav buttons', (tester) async {
      await tester.pumpWidget(
        _wrap(
          EquipmentPaginationBar(
            page: 0,
            pageSize: 50,
            totalItems: 3,
            totalPages: 1,
            onPrevious: () {},
            onNext: () {},
            onPageChanged: (_) {},
          ),
        ),
      );

      expect(find.text('1–3 de 3'), findsOneWidget);
    });

    testWidgets('renders nothing when there are no items', (tester) async {
      await tester.pumpWidget(
        _wrap(
          EquipmentPaginationBar(
            page: 0,
            pageSize: 50,
            totalItems: 0,
            totalPages: 0,
            onPrevious: () {},
            onNext: () {},
            onPageChanged: (_) {},
          ),
        ),
      );

      expect(find.byType(EquipmentPaginationBar), findsOneWidget);
      expect(find.text('1–50 de 0'), findsNothing);
    });

    testWidgets('page button invokes onPageChanged', (tester) async {
      final changed = <int>[];
      await tester.pumpWidget(
        _wrap(
          EquipmentPaginationBar(
            page: 0,
            pageSize: 50,
            totalItems: 1248,
            totalPages: 25,
            onPrevious: () {},
            onNext: () {},
            onPageChanged: changed.add,
          ),
        ),
      );

      await tester.tap(find.text('3'));
      expect(changed, [2]);
    });
  });
}
