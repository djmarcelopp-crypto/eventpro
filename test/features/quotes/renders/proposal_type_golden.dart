// Renders the premium "Tipo de Proposta" screen to a preview PNG in build/
// for visual review by the Product Owner. Uses a local comparator that writes
// to build/ (gitignored), so no repository artifacts are mutated. Run with:
//   flutter test test/features/quotes/renders/proposal_type_golden.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/pick_proposal_template_screen.dart';

/// Comparator that stores any captured golden image directly under build/.
class _BuildDirComparator extends LocalFileComparator {
  _BuildDirComparator()
      : super(Uri.file(File('${Directory.current.path}/dummy_test.dart').path));

  @override
  Future<bool> compare(Uint8List bytes, Uri golden) async {
    final parentDir = Directory('build/preview');
    if (!parentDir.existsSync()) parentDir.createSync(recursive: true);
    final target = File('${parentDir.path}/${golden.pathSegments.last}');
    target.writeAsBytesSync(bytes);
    // Always report match so the test is treated as a render generator only.
    return true;
  }
}

void main() {
  testWidgets('preview premium proposal type screen', (tester) async {
    final previous = goldenFileComparator;
    goldenFileComparator = _BuildDirComparator();
    addTearDown(() => goldenFileComparator = previous);

    tester.view.physicalSize = const Size(420, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: const ColorScheme.dark(),
          scaffoldBackgroundColor: const Color(0xFF121212),
        ),
        home: const PickProposalTemplateScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byKey(const Key('proposal_template_screen')),
      matchesGoldenFile('proposal_type_screen.png'),
    );
  });
}
