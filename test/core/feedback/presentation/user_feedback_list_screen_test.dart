import 'package:eventpro/core/feedback/data/repositories/user_feedback_repository.dart';
import 'package:eventpro/core/feedback/models/user_feedback.dart';
import 'package:eventpro/core/feedback/presentation/user_feedback_list_screen.dart';
import 'package:eventpro/core/feedback/providers/user_feedback_repository_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUserFeedbackRepository implements UserFeedbackRepository {
  _FakeUserFeedbackRepository(this._items);

  final List<UserFeedback> _items;

  @override
  Future<List<UserFeedback>> listNewestFirst() async => List.of(_items);

  @override
  Future<List<UserFeedback>> listByContext(String contextKey) async =>
      _items.where((f) => f.contextKey == contextKey).toList();

  @override
  Future<UserFeedback?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(UserFeedback feedback) async {}

  @override
  Future<bool> delete(String id) async {
    _items.removeWhere((f) => f.id == id);
    return true;
  }
}

Widget _buildApp(UserFeedbackRepository repository) {
  return ProviderScope(
    overrides: [
      userFeedbackRepositoryProvider.overrideWithValue(repository),
    ],
    child: const MaterialApp(home: UserFeedbackListScreen()),
  );
}

void main() {
  testWidgets(
    'exibe contador agregado, rótulos de reação e data/hora',
    (tester) async {
      final repository = _FakeUserFeedbackRepository([
        UserFeedback(
          id: 'fb-1',
          contextKey: 'quotes_search',
          reaction: UserFeedbackReaction.positive,
          comment: 'A busca ajudou muito',
          createdAt: DateTime(2026, 8, 3, 10, 30),
        ),
        UserFeedback(
          id: 'fb-2',
          contextKey: 'quotes_search',
          reaction: UserFeedbackReaction.negative,
          createdAt: DateTime(2026, 8, 3, 11, 0),
        ),
      ]);

      await tester.pumpWidget(_buildApp(repository));
      await tester.pumpAndSettle();

      expect(find.text('2'), findsOneWidget); // total
      expect(find.text('1'), findsNWidgets(2)); // 1 positivo + 1 negativo
      expect(find.text('Busca ajudou'), findsOneWidget);
      expect(find.text('Busca não ajudou'), findsOneWidget);
      expect(find.text('A busca ajudou muito'), findsOneWidget);
      expect(find.text('03/08/2026 10:30'), findsOneWidget);
    },
  );

  testWidgets('filtro por reação mostra apenas os itens da categoria', (
    tester,
  ) async {
    final repository = _FakeUserFeedbackRepository([
      UserFeedback(
        id: 'fb-pos',
        contextKey: 'quotes_search',
        reaction: UserFeedbackReaction.positive,
        createdAt: DateTime(2026, 8, 3, 10, 0),
      ),
      UserFeedback(
        id: 'fb-neg',
        contextKey: 'quotes_search',
        reaction: UserFeedbackReaction.negative,
        createdAt: DateTime(2026, 8, 3, 11, 0),
      ),
    ]);

    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('user_feedback_filter_negative')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Busca não ajudou'), findsOneWidget);
    expect(find.text('Busca ajudou'), findsNothing);
  });

  testWidgets('excluir pede confirmação e remove o feedback', (tester) async {
    final repository = _FakeUserFeedbackRepository([
      UserFeedback(
        id: 'fb-del',
        contextKey: 'quotes_search',
        reaction: UserFeedbackReaction.positive,
        createdAt: DateTime(2026, 8, 3, 10, 0),
      ),
    ]);

    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('user_feedback_delete_fb-del')));
    await tester.pumpAndSettle();

    expect(find.text('Excluir feedback?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('user_feedback_delete_confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Nenhum feedback coletado ainda'), findsOneWidget);
  });

  testWidgets('sem feedback exibe estado vazio', (tester) async {
    final repository = _FakeUserFeedbackRepository([]);

    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('Nenhum feedback coletado ainda'), findsOneWidget);
  });
}
