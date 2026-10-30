import 'package:flutter/material.dart';

import '../../../core/widgets/feedback/module_empty_state.dart';

/// Estado vazio da tela de Clientes — composição única dos módulos.
///
/// O desenho (tile com filete dourado, título de uma linha, apoio curto e um
/// CTA) vive em [ModuleEmptyState], para que as seis telas de módulo mostrem
/// o MESMO momento vazio. A chave desta tela e a ação continuam aqui.
class ClientsEmptyState extends StatelessWidget {
  const ClientsEmptyState({super.key, required this.onNewClient});

  final VoidCallback onNewClient;

  @override
  Widget build(BuildContext context) {
    return ModuleEmptyState(
      key: const Key('clients_empty_state'),
      icon: Icons.people_outline,
      title: 'Nenhum cliente cadastrado',
      message: 'Cadastre seu primeiro cliente para começar.',
      actionLabel: 'Novo cliente',
      actionKey: const Key('clients_empty_new_button'),
      onAction: onNewClient,
    );
  }
}
