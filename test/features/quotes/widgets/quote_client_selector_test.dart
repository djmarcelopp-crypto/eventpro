import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/providers/clients_provider.dart';
import 'package:eventpro/features/quotes/widgets/quote_client_selector.dart';

import '../quotes_test_helpers.dart';

void main() {
  group('QuoteClientSelectorSheet', () {
    /// Monta uma rota base que, ao tocar em "Abrir seletor", exibe o seletor
    /// de cliente via [showQuoteClientSelector] e captura o cliente retornado
    /// em [onResult].
    Future<void> pumpSelectorApp(
      WidgetTester tester, {
      required List<Client> baseClients,
      required List<Client> providerClients,
      required void Function(Client?) onResult,
    }) async {
      final clientsOverride = clientsProvider.overrideWith(
        () => _StaticClientsNotifier(providerClients),
      );
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    key: const Key('open_client_selector'),
                    onPressed: () async {
                      final result = await showQuoteClientSelector(
                        context: context,
                        clients: baseClients,
                        selectedClientId: null,
                      );
                      onResult(result);
                    },
                    child: const Text('Abrir'),
                  );
                },
              ),
            ),
          ),
          // Rota simulada de cadastro: ao abrir, já "salva" e volta true
          // (equivalente ao context.pop(true) do NewClientScreen real).
          GoRoute(
            path: '/clients/new',
            builder: (context, state) {
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('fake_save_client'),
                    onPressed: () => context.pop(true),
                    child: const Text('Salvar'),
                  ),
                ),
              );
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [clientsOverride],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_client_selector')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'botão "Novo cliente" é permanente (mesmo com clientes cadastrados e '
      'busca sem resultado)',
      (tester) async {
        await pumpSelectorApp(
          tester,
          baseClients: [sampleClient(id: 'client-1', name: 'Maria Silva')],
          providerClients: [sampleClient(id: 'client-1', name: 'Maria Silva')],
          onResult: (client) {},
        );

        // Botão permanente presente.
        expect(
          find.byKey(const Key('quote_new_client_button')),
          findsOneWidget,
        );

        // Busca sem resultado: a lista esvazia mas o botão permanece.
        await tester.enterText(
          find.byKey(const Key('quote_client_search_field')),
          'zzz-inexistente',
        );
        await tester.pump();
        expect(
          find.text('Nenhum cliente encontrado para a busca.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('quote_new_client_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'fluxo completo: cadastra, volta ao seletor e retorna automaticamente '
      'o cliente recém-criado',
      (tester) async {
        final baseClients = [sampleClient(id: 'client-1', name: 'Maria Silva')];
        // Provider fake já contém o recém-cadastrado (equivalente ao cadastro
        // efetivado pelo NewClientScreen no provider real, que adiciona via
        // addClient ao clientsProvider).
        final providerClients = [
          ...baseClients,
          sampleClient(id: 'client-9', name: 'Novo Cliente Beta'),
        ];

        Client? captured;
        await pumpSelectorApp(
          tester,
          baseClients: baseClients,
          providerClients: providerClients,
          onResult: (client) => captured = client,
        );

        // Lista inicial: o recém-criado NÃO estava na fotografia base? Como o
        // seletor mescla com o provider vivo, ele JÁ aparece. Confirma que o
        // botão de cadastro está visível e a lista usa dados vivos.
        expect(find.text('Novo Cliente Beta'), findsOneWidget);

        // Toca em "Novo cliente": navega para o cadastro por cima, sem fechar.
        await tester.tap(find.byKey(const Key('quote_new_client_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('fake_save_client')), findsOneWidget);

        // Simula o salvamento do NewClientScreen (pop true).
        await tester.tap(find.byKey(const Key('fake_save_client')));
        await tester.pumpAndSettle();

        // O seletor detecta o recém-criado e fecha retornando-o. Como usamos
        // o entry real showQuoteClientSelector, o valor chega a onResult.
        expect(captured?.id, 'client-9');
        expect(captured?.name, 'Novo Cliente Beta');
      },
    );
  });
}

/// Notifier fixo com uma lista pré-determinada de clientes. Não consulta o
/// repositório real (não usa addClient), apenas devolve a lista simulada.
class _StaticClientsNotifier extends ClientsNotifier {
  _StaticClientsNotifier(List<Client> clients) : _clients = clients;

  final List<Client> _clients;

  @override
  List<Client> build() => _clients;
}
