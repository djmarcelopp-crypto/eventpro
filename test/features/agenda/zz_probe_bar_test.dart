import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';

import 'agenda_test_helpers.dart';

void main() {
  testWidgets('probe top bar widths', (tester) async {
    tester.view.physicalSize = const Size(1584, 993);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpAgendaApp(
      tester,
      today: DateTime(2026, 10, 21, 9),
      blocks: [
        AgendaBlock(
          id: 'a',
          title: 'Evento',
          start: DateTime(2026, 10, 21, 18),
          end: DateTime(2026, 10, 21, 20),
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 1),
        ),
      ],
    );
    for (final key in [
      'agenda_brand_wordmark',
      'agenda_view_mode_toggle',
      'agenda_quick_ask',
      'agenda_power_mode_switch',
      'agenda_source_toggle',
      'agenda_new_commitment_button',
      'agenda_operator_avatar',
    ]) {
      final f = find.byKey(Key(key));
      if (f.evaluate().isEmpty) {
        // ignore: avoid_print
        print('PROBE $key MISSING');
        continue;
      }
      final r = tester.getRect(f.first);
      // ignore: avoid_print
      print('PROBE $key ${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} w=${r.width.toStringAsFixed(1)} h=${r.height.toStringAsFixed(1)}');
    }
    // ignore: avoid_print
    print('PROBE screen=1584');
  });
}
