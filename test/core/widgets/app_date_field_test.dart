import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/core/widgets/app_date_field.dart';

void main() {
  Widget wrap(Widget child, {GlobalKey<FormState>? formKey}) {
    return MaterialApp(
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('pt', 'BR')],
      home: Scaffold(
        body: Form(
          key: formKey,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
  }

  group('AppDateField', () {
    testWidgets('digitação completa aplica a máscara e comita a data', (
      tester,
    ) async {
      DateTime? committed;

      await tester.pumpWidget(
        wrap(
          AppDateField(
            fieldKey: const Key('date_field'),
            label: 'Data',
            value: null,
            onChanged: (value) => committed = value,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          ),
        ),
      );

      await tester.enterText(find.byKey(const Key('date_field')), '30072026');
      await tester.pump();

      expect(find.text('30/07/2026'), findsOneWidget);
      expect(committed, DateTime(2026, 7, 30));
    });

    testWidgets('colar texto já formatado também é aceito', (tester) async {
      DateTime? committed;

      await tester.pumpWidget(
        wrap(
          AppDateField(
            fieldKey: const Key('date_field'),
            label: 'Data',
            value: null,
            onChanged: (value) => committed = value,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          ),
        ),
      );

      await tester.enterText(find.byKey(const Key('date_field')), '30/07/2026');
      await tester.pump();

      expect(committed, DateTime(2026, 7, 30));
    });

    testWidgets(
      'data inexistente não comita e acusa erro de formato ao validar',
      (tester) async {
        final formKey = GlobalKey<FormState>();
        DateTime? committed;

        await tester.pumpWidget(
          wrap(
            formKey: formKey,
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: null,
              onChanged: (value) => committed = value,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            ),
          ),
        );

        await tester.enterText(find.byKey(const Key('date_field')), '31022026');
        await tester.pump();

        expect(committed, isNull);

        formKey.currentState!.validate();
        await tester.pump();

        expect(
          find.text('Data inválida. Use o formato DD/MM/AAAA.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('campo opcional vazio não acusa erro ao validar', (
      tester,
    ) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        wrap(
          formKey: formKey,
          AppDateField(
            fieldKey: const Key('date_field'),
            label: 'Data',
            value: null,
            onChanged: (_) {},
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          ),
        ),
      );

      final isValid = formKey.currentState!.validate();
      await tester.pump();

      expect(isValid, isTrue);
      expect(
        find.text('Data inválida. Use o formato DD/MM/AAAA.'),
        findsNothing,
      );
    });

    testWidgets(
      'campo obrigatório vazio sempre acusa erro, mesmo sem requiredErrorText',
      (tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          wrap(
            formKey: formKey,
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: null,
              onChanged: (_) {},
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              optional: false,
            ),
          ),
        );

        final isValid = formKey.currentState!.validate();
        await tester.pump();

        expect(isValid, isFalse);
        expect(find.text('Informe uma data.'), findsOneWidget);
      },
    );

    testWidgets(
      'campo obrigatório vazio respeita requiredErrorText customizado',
      (tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          wrap(
            formKey: formKey,
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: null,
              onChanged: (_) {},
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              optional: false,
              requiredErrorText: 'Informe a data do evento.',
            ),
          ),
        );

        formKey.currentState!.validate();
        await tester.pump();

        expect(find.text('Informe a data do evento.'), findsOneWidget);
      },
    );

    testWidgets(
      'data digitada antes de firstDate não comita e acusa erro de intervalo',
      (tester) async {
        final formKey = GlobalKey<FormState>();
        DateTime? committed;

        await tester.pumpWidget(
          wrap(
            formKey: formKey,
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: null,
              onChanged: (value) => committed = value,
              firstDate: DateTime(2025, 1, 1),
              lastDate: DateTime(2030, 12, 31),
            ),
          ),
        );

        await tester.enterText(find.byKey(const Key('date_field')), '31122024');
        await tester.pump();

        expect(committed, isNull);

        formKey.currentState!.validate();
        await tester.pump();

        expect(
          find.text('Informe uma data entre 01/01/2025 e 31/12/2030.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'data digitada depois de lastDate não comita e acusa erro de intervalo',
      (tester) async {
        final formKey = GlobalKey<FormState>();
        DateTime? committed;

        await tester.pumpWidget(
          wrap(
            formKey: formKey,
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: null,
              onChanged: (value) => committed = value,
              firstDate: DateTime(2025, 1, 1),
              lastDate: DateTime(2030, 12, 31),
            ),
          ),
        );

        await tester.enterText(find.byKey(const Key('date_field')), '01012031');
        await tester.pump();

        expect(committed, isNull);

        formKey.currentState!.validate();
        await tester.pump();

        expect(
          find.text('Informe uma data entre 01/01/2025 e 31/12/2030.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('data digitada dentro do intervalo comita normalmente', (
      tester,
    ) async {
      DateTime? committed;

      await tester.pumpWidget(
        wrap(
          AppDateField(
            fieldKey: const Key('date_field'),
            label: 'Data',
            value: null,
            onChanged: (value) => committed = value,
            firstDate: DateTime(2025, 1, 1),
            lastDate: DateTime(2030, 12, 31),
          ),
        ),
      );

      await tester.enterText(find.byKey(const Key('date_field')), '15062027');
      await tester.pump();

      expect(committed, DateTime(2027, 6, 15));
    });

    testWidgets(
      'botão de calendário abre o diálogo compartilhado com título curto',
      (tester) async {
        DateTime? committed;

        await tester.pumpWidget(
          wrap(
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: DateTime(2026, 7, 30),
              onChanged: (value) => committed = value,
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('date_field_calendar_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AppDatePickerDialog), findsOneWidget);
        expect(find.text('Data'), findsWidgets);

        await tester.tap(
          find.byKey(const Key('app_date_picker_dialog_confirm')),
        );
        await tester.pumpAndSettle();

        expect(committed, DateTime(2026, 7, 30));
        expect(find.text('30/07/2026'), findsOneWidget);
      },
    );

    testWidgets(
      'diálogo do calendário permite digitar manualmente uma nova data',
      (tester) async {
        DateTime? committed;

        await tester.pumpWidget(
          wrap(
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: DateTime(2026, 7, 30),
              onChanged: (value) => committed = value,
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('date_field_calendar_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('app_date_picker_dialog_text_field')),
          '25122026',
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('app_date_picker_dialog_confirm')),
        );
        await tester.pumpAndSettle();

        expect(committed, DateTime(2026, 12, 25));
        expect(find.text('25/12/2026'), findsOneWidget);
      },
    );

    testWidgets(
      'diálogo do calendário rejeita data digitada fora do intervalo',
      (tester) async {
        await tester.pumpWidget(
          wrap(
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: null,
              onChanged: (_) {},
              firstDate: DateTime(2025, 1, 1),
              lastDate: DateTime(2025, 12, 31),
              initialPickerDate: DateTime(2025, 6, 1),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('date_field_calendar_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('app_date_picker_dialog_text_field')),
          '01012026',
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('app_date_picker_dialog_confirm')),
        );
        await tester.pump();

        // The dialog stays open and reports the range error instead of
        // popping an out-of-range date.
        expect(find.byType(AppDatePickerDialog), findsOneWidget);
        expect(
          find.text('Informe uma data entre 01/01/2025 e 31/12/2025.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('botão de limpar remove a data quando o campo é opcional', (
      tester,
    ) async {
      DateTime? committed = DateTime(2026, 7, 30);

      await tester.pumpWidget(
        wrap(
          AppDateField(
            fieldKey: const Key('date_field'),
            label: 'Data',
            value: DateTime(2026, 7, 30),
            onChanged: (value) => committed = value,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          ),
        ),
      );

      expect(find.text('30/07/2026'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();

      expect(committed, isNull);
      expect(find.text('30/07/2026'), findsNothing);
    });

    testWidgets(
      'exibe sempre DD/MM/AAAA após o blur, mesmo sem foco no campo',
      (tester) async {
        await tester.pumpWidget(
          wrap(
            AppDateField(
              fieldKey: const Key('date_field'),
              label: 'Data',
              value: DateTime(2026, 7, 30),
              onChanged: (_) {},
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            ),
          ),
        );

        expect(find.text('30/07/2026'), findsOneWidget);

        await tester.tap(find.byKey(const Key('date_field')));
        await tester.pump();

        expect(find.text('30/07/2026'), findsOneWidget);
      },
    );

    testWidgets(
      'texto inválido invalida o valor anterior, notifica null uma vez '
      'e mantém o texto bruto',
      (tester) async {
        DateTime? committed = DateTime(2026, 7, 30);
        var nullNotifications = 0;

        await tester.pumpWidget(
          wrap(
            StatefulBuilder(
              builder: (context, setState) {
                return AppDateField(
                  fieldKey: const Key('date_field'),
                  label: 'Data',
                  value: committed,
                  onChanged: (value) {
                    setState(() {
                      committed = value;
                      if (value == null) {
                        nullNotifications++;
                      }
                    });
                  },
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
              },
            ),
          ),
        );

        await tester.enterText(find.byKey(const Key('date_field')), '31022026');
        await tester.pump();

        expect(committed, isNull);
        expect(nullNotifications, 1);
        expect(find.text('31/02/2026'), findsOneWidget);

        // Further edits that remain invalid must not notify null again.
        await tester.enterText(find.byKey(const Key('date_field')), '300720');
        await tester.pump();

        expect(committed, isNull);
        expect(nullNotifications, 1);
        expect(find.text('30/07/20'), findsOneWidget);
      },
    );

    testWidgets(
      'após invalidar, completar uma data válida volta a notificar o DateTime',
      (tester) async {
        DateTime? committed = DateTime(2026, 7, 30);

        await tester.pumpWidget(
          wrap(
            StatefulBuilder(
              builder: (context, setState) {
                return AppDateField(
                  fieldKey: const Key('date_field'),
                  label: 'Data',
                  value: committed,
                  onChanged: (value) => setState(() => committed = value),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
              },
            ),
          ),
        );

        await tester.enterText(find.byKey(const Key('date_field')), '31022026');
        await tester.pump();
        expect(committed, isNull);

        await tester.enterText(find.byKey(const Key('date_field')), '25122026');
        await tester.pump();

        expect(committed, DateTime(2026, 12, 25));
        expect(find.text('25/12/2026'), findsOneWidget);
      },
    );

    testWidgets(
      'apagar o texto de um campo opcional notifica null e permite vazio',
      (tester) async {
        final formKey = GlobalKey<FormState>();
        DateTime? committed = DateTime(2026, 7, 30);

        await tester.pumpWidget(
          wrap(
            formKey: formKey,
            StatefulBuilder(
              builder: (context, setState) {
                return AppDateField(
                  fieldKey: const Key('date_field'),
                  label: 'Data',
                  value: committed,
                  onChanged: (value) => setState(() => committed = value),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
              },
            ),
          ),
        );

        await tester.enterText(find.byKey(const Key('date_field')), '');
        await tester.pump();

        expect(committed, isNull);
        expect(formKey.currentState!.validate(), isTrue);
      },
    );
  });

  group('showAppDatePicker / AppDatePickerDialog', () {
    testWidgets('título curto é renderizado por completo, sem overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('pt', 'BR')],
          home: Scaffold(
            body: AppDatePickerDialog(
              title: 'Data',
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
              initialDate: DateTime(2026, 7, 30),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final renderParagraph = tester.renderObject<RenderParagraph>(
        find.text('Data').first,
      );

      expect(
        renderParagraph.didExceedMaxLines,
        isFalse,
        reason:
            'the dialog title must render fully within its max lines, '
            'never falling back to ellipsis/clipping',
      );
    });

    testWidgets(
      'título mais longo continua sem truncar em viewport de desktop',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('pt', 'BR')],
            home: Scaffold(
              body: AppDatePickerDialog(
                title: 'Início do período',
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
                initialDate: DateTime(2026, 7, 30),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final renderParagraph = tester.renderObject<RenderParagraph>(
          find.text('Início do período').first,
        );

        expect(renderParagraph.didExceedMaxLines, isFalse);
      },
    );

    testWidgets(
      'confirma a data inicial sem interação, igual ao calendário nativo',
      (tester) async {
        DateTime? result;

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('pt', 'BR')],
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await showAppDatePicker(
                      context: context,
                      initialDate: DateTime(2026, 7, 30),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('abrir'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('app_date_picker_dialog_confirm')),
        );
        await tester.pumpAndSettle();

        expect(result, DateTime(2026, 7, 30));
      },
    );

    testWidgets('cancelar retorna null e não altera nada', (tester) async {
      DateTime? result = DateTime(2000);
      var called = false;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('pt', 'BR')],
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  called = true;
                  result = await showAppDatePicker(
                    context: context,
                    initialDate: DateTime(2026, 7, 30),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app_date_picker_dialog_cancel')));
      await tester.pumpAndSettle();

      expect(called, isTrue);
      expect(result, isNull);
    });
  });
}
