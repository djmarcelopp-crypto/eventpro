import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Search field used by the clients list.
///
/// Shows a search icon, a hint and a visual ⌘K shortcut badge while empty.
class ClientSearchField extends StatefulWidget {
  const ClientSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<ClientSearchField> createState() => _ClientSearchFieldState();
}

class _ClientSearchFieldState extends State<ClientSearchField> {
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _focus() {
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        const SingleActivator(
          LogicalKeyboardKey.keyK,
          meta: true,
        ): const _FocusSearchIntent(),
      },
      child: Actions(
        actions: {
          _FocusSearchIntent: CallbackAction<_FocusSearchIntent>(
            onInvoke: (_) {
              _focus();
              return null;
            },
          ),
        },
        child: TextField(
          key: const Key('client_search_field'),
          controller: widget.controller,
          focusNode: _focusNode,
          onChanged: widget.onChanged,
          style: AppTextStyles.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Buscar por nome, CPF/CNPJ, e-mail ou telefone...',
            hintStyle: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
            prefixIcon: const Icon(Icons.search, color: AppColors.primary),
            suffixIcon: widget.controller.text.isEmpty
                ? const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: _ShortcutBadge(),
                  )
                : IconButton(
                    key: const Key('client_search_clear'),
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: AppColors.secondaryText,
                    ),
                    tooltip: 'Limpar busca',
                    onPressed: () {
                      widget.controller.clear();
                      widget.onChanged('');
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutBadge extends StatelessWidget {
  const _ShortcutBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        '⌘K',
        style: AppTextStyles.caption.copyWith(
          color: AppColors.secondaryText,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FocusSearchIntent extends Intent {
  const _FocusSearchIntent();
}
