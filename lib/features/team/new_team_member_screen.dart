import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/media/utils/app_image_validator.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/feedback/app_error_state.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import '../../core/widgets/primary_button.dart';
import '../catalog/utils/brazilian_currency_input_formatter.dart';
import '../quotes/utils/quote_money_display.dart';
import 'data/services/team_image_picker_service.dart';
import 'data/services/team_image_storage_service.dart';
import 'models/team_member.dart';
import 'models/team_member_status.dart';
import 'models/team_role.dart';
import 'providers/team_image_services_provider.dart';
import 'providers/team_member_provider.dart';
import 'providers/team_role_provider.dart';
import 'team_feedback.dart';
import 'widgets/team_image_form_section.dart';
import 'widgets/team_page_header.dart';
import 'widgets/team_professional_rating.dart';

class NewTeamMemberScreen extends ConsumerStatefulWidget {
  const NewTeamMemberScreen({super.key, this.memberId});

  final String? memberId;

  @override
  ConsumerState<NewTeamMemberScreen> createState() =>
      _NewTeamMemberScreenState();
}

class _NewTeamMemberScreenState extends ConsumerState<NewTeamMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _dailyRateController = TextEditingController();
  final _observationsController = TextEditingController();
  final _pixController = TextEditingController();
  final _pixHolderNameController = TextEditingController();
  final _bankController = TextEditingController();
  final _agencyController = TextEditingController();
  final _accountController = TextEditingController();

  String? _roleId;
  TeamMemberStatus _status = TeamMemberStatus.active;
  TeamMemberAccountType? _accountType;
  TeamMemberAccountHolderType? _accountHolderType;
  int? _professionalRating;
  var _isSaving = false;
  var _initializedForEdit = false;

  TeamImageStorageService? _imageStorage;
  TeamImagePickerService? _imagePicker;

  String? _originalPhotoReference;
  String? _stagedPhotoReference;
  var _removePhotoRequested = false;
  var _pickingPhoto = false;

  bool get _isEditing => widget.memberId != null;

  String? get _previewPhotoReference {
    if (_stagedPhotoReference != null) {
      return _stagedPhotoReference;
    }
    if (_removePhotoRequested) {
      return null;
    }
    return _originalPhotoReference;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _dailyRateController.dispose();
    _observationsController.dispose();
    _pixController.dispose();
    _pixHolderNameController.dispose();
    _bankController.dispose();
    _agencyController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _imageStorage ??= ref.read(teamImageStorageProvider);
    _imagePicker ??= ref.read(teamImagePickerProvider);
    _tryInitializeForEdit();
  }

  void _tryInitializeForEdit() {
    if (!_isEditing || _initializedForEdit) {
      return;
    }
    final member = ref
        .read(teamMemberProvider.notifier)
        .findById(widget.memberId!);
    if (member == null) {
      return;
    }
    _initializedForEdit = true;
    _nameController.text = member.name;
    _phoneController.text = member.phone;
    _emailController.text = member.email ?? '';
    _dailyRateController.text = QuoteMoneyDisplay.formatForInput(
      member.dailyRate,
    );
    _observationsController.text = member.observations;
    _roleId = member.roleId;
    _status = member.status;
    _pixController.text = member.pix ?? '';
    _pixHolderNameController.text = member.pixHolderName ?? '';
    _bankController.text = member.bank ?? '';
    _agencyController.text = member.agency ?? '';
    _accountController.text = member.account ?? '';
    _accountType = member.accountType;
    _accountHolderType = member.accountHolderType;
    _professionalRating = member.professionalRating;
    _originalPhotoReference = member.photoReference;
  }

  List<TeamRole> _rolesForDropdown(List<TeamRole> all) {
    if (_isEditing && _roleId != null) {
      final current = all.where((role) => role.id == _roleId).firstOrNull;
      if (current != null && !current.active) {
        return [
          current,
          ...all.where((role) => role.active && role.id != _roleId),
        ];
      }
    }
    return all.where((role) => role.active).toList(growable: false);
  }

  Future<void> _handleSelectPhoto() async {
    if (_pickingPhoto || _isSaving) {
      return;
    }

    setState(() => _pickingPhoto = true);

    try {
      final picker = _imagePicker;
      if (picker == null) {
        _showPhotoError('Não foi possível abrir o seletor de imagens.');
        return;
      }

      final pickResult = await picker.pickImage();
      if (pickResult == null || !mounted) {
        return;
      }

      final validation = await AppImageValidator.validate(pickResult.bytes);
      if (!validation.isValid) {
        _showPhotoError(validation.errorMessage!);
        return;
      }

      final storage = _imageStorage;
      if (storage == null) {
        _showPhotoError('Não foi possível salvar a foto. Tente novamente.');
        return;
      }

      if (_stagedPhotoReference != null) {
        await storage.discardStaged(_stagedPhotoReference);
      }

      final stagedReference = await storage.stageFromPick(
        bytes: pickResult.bytes,
        extension: pickResult.extension,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _stagedPhotoReference = stagedReference;
        _removePhotoRequested = false;
      });
    } catch (_) {
      if (mounted) {
        _showPhotoError('Não foi possível selecionar a foto. Tente novamente.');
      }
    } finally {
      if (mounted) {
        setState(() => _pickingPhoto = false);
      }
    }
  }

  Future<void> _handleRemovePhoto() async {
    final storage = _imageStorage;
    if (_stagedPhotoReference != null) {
      await storage?.discardStaged(_stagedPhotoReference);
    }
    if (mounted) {
      setState(() {
        _stagedPhotoReference = null;
        _removePhotoRequested = true;
      });
    }
  }

  void _showPhotoError(String message) {
    if (!mounted) {
      return;
    }
    TeamFeedbackPresenter.showError(message);
  }

  Future<void> _onSave() async {
    if (_isSaving) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_roleId == null) {
      TeamFeedbackPresenter.showError('Selecione uma função.');
      return;
    }

    final dailyRate = QuoteMoneyDisplay.parseNonNegativeCents(
      _dailyRateController.text,
    );
    if (dailyRate == null) {
      TeamFeedbackPresenter.showError('Informe uma diária válida.');
      return;
    }

    setState(() => _isSaving = true);

    final storage = _imageStorage;
    final now = DateTime.now();

    // Resolve a referência final da foto antes de persistir (espelho do fluxo
    // do Estoque): staged -> commit, remoção -> limpa, senão mantém original.
    final ownerId =
        widget.memberId ?? DateTime.now().microsecondsSinceEpoch.toString();
    String? finalPhotoReference;
    String? rollbackReference;
    var clearPhotoReference = false;

    try {
      if (_stagedPhotoReference != null && storage != null) {
        final committedReference = await storage.commitStaged(
          stagedReference: _stagedPhotoReference!,
          ownerId: ownerId,
        );
        rollbackReference = committedReference;
        finalPhotoReference = committedReference;
      } else if (_removePhotoRequested) {
        finalPhotoReference = null;
        clearPhotoReference = _isEditing;
      } else {
        finalPhotoReference = _originalPhotoReference;
      }

      final email = _emailController.text.trim();
      final pix = _pixController.text.trim();
      final pixHolderName = _pixHolderNameController.text.trim();
      final bank = _bankController.text.trim();
      final agency = _agencyController.text.trim();
      final account = _accountController.text.trim();

      final draft = TeamMember(
        id: widget.memberId ?? '',
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        email: email.isEmpty ? null : email,
        roleId: _roleId!,
        dailyRate: dailyRate,
        status: _status,
        observations: _observationsController.text.trim(),
        photoReference: finalPhotoReference,
        pix: pix.isEmpty ? null : pix,
        pixHolderName: pixHolderName.isEmpty ? null : pixHolderName,
        bank: bank.isEmpty ? null : bank,
        agency: agency.isEmpty ? null : agency,
        account: account.isEmpty ? null : account,
        accountType: _accountType,
        accountHolderType: _accountHolderType,
        professionalRating: _professionalRating,
        createdAt: now,
        updatedAt: now,
      );

      final notifier = ref.read(teamMemberProvider.notifier);
      final result = _isEditing
          ? await notifier.updateMember(
              draft.copyWith(clearPhotoReference: clearPhotoReference),
            )
          : await notifier.addMember(draft);

      if (!mounted) {
        return;
      }

      setState(() => _isSaving = false);

      if (!result.isSuccess) {
        if (rollbackReference != null) {
          await storage?.deleteCommitted(rollbackReference);
        }
        TeamFeedbackPresenter.showError(
          TeamFeedbackPresenter.memberWriteError(result),
        );
        return;
      }

      _stagedPhotoReference = null;
      _removePhotoRequested = false;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (_isEditing) {
          context.go(AppRoutes.team);
          TeamFeedbackPresenter.showSnackBar(TeamFeedback.memberUpdated);
        } else {
          Navigator.of(context).pop(true);
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _isSaving = false);
      if (rollbackReference != null) {
        await storage?.deleteCommitted(rollbackReference);
      }
      TeamFeedbackPresenter.showError(
        'Não foi possível salvar o colaborador. Tente novamente.',
      );
    }
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: AppTextStyles.caption.copyWith(
        color: AppColors.primary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 2.2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rolesAsync = ref.watch(teamRoleProvider);
    final roles = _rolesForDropdown(rolesAsync.value ?? const []);

    return Scaffold(
      appBar: TeamPageHeader(
        title: _isEditing ? 'EDITAR COLABORADOR' : 'NOVO COLABORADOR',
        onBack: () => context.pop(),
      ),
      body: rolesAsync.when(
        data: (_) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final nameField = AppTextField(
                            key: const Key('team_form_name'),
                            label: 'Nome',
                            controller: _nameController,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Informe o nome.';
                              }
                              return null;
                            },
                          );
                          final phoneField = AppTextField(
                            key: const Key('team_form_phone'),
                            label: 'Telefone',
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Informe o telefone.';
                              }
                              return null;
                            },
                          );
                          final emailField = AppTextField(
                            key: const Key('team_form_email'),
                            label: 'E-mail (opcional)',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                          );
                          final rateField = AppTextField(
                            key: const Key('team_form_daily_rate'),
                            label: 'Diária',
                            controller: _dailyRateController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              BrazilianCurrencyInputFormatter(),
                            ],
                            validator: (value) {
                              if (QuoteMoneyDisplay.parseNonNegativeCents(
                                    value,
                                  ) ==
                                  null) {
                                return 'Informe uma diária válida.';
                              }
                              return null;
                            },
                          );

                          if (constraints.maxWidth >= 640) {
                            return Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: nameField),
                                    const SizedBox(width: 16),
                                    Expanded(child: phoneField),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: emailField),
                                    const SizedBox(width: 16),
                                    Expanded(child: rateField),
                                  ],
                                ),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              nameField,
                              const SizedBox(height: 16),
                              phoneField,
                              const SizedBox(height: 16),
                              emailField,
                              const SizedBox(height: 16),
                              rateField,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        key: const Key('team_form_role'),
                        initialValue: _roleId,
                        decoration: const InputDecoration(labelText: 'Função'),
                        items: [
                          for (final role in roles)
                            DropdownMenuItem(
                              value: role.id,
                              child: Text(
                                role.active
                                    ? role.name
                                    : '${role.name} (inativa)',
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() => _roleId = value),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Selecione uma função.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<TeamMemberStatus>(
                        key: const Key('team_form_status'),
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: [
                          for (final status in TeamMemberStatus.values)
                            DropdownMenuItem(
                              value: status,
                              child: Text(status.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _status = value);
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      _sectionTitle(context, 'PAGAMENTO'),
                      const SizedBox(height: 16),
                      AppTextField(
                        key: const Key('team_form_pix'),
                        label: 'PIX (opcional)',
                        controller: _pixController,
                        hint: 'Chave aleatória, CPF/CNPJ, e-mail ou telefone',
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        key: const Key('team_form_pix_holder'),
                        label: 'Nome do titular do PIX (opcional)',
                        controller: _pixHolderNameController,
                        hint: 'Nome de quem recebe as diárias',
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final bankField = AppTextField(
                            key: const Key('team_form_bank'),
                            label: 'Banco (opcional)',
                            controller: _bankController,
                          );
                          final agencyField = AppTextField(
                            key: const Key('team_form_agency'),
                            label: 'Agência (opcional)',
                            controller: _agencyController,
                          );
                          final accountField = AppTextField(
                            key: const Key('team_form_account'),
                            label: 'Conta (opcional)',
                            controller: _accountController,
                          );
                          final accountTypeField =
                              DropdownButtonFormField<TeamMemberAccountType>(
                                key: const Key('team_form_account_type'),
                                initialValue: _accountType,
                                decoration: const InputDecoration(
                                  labelText: 'Tipo de conta',
                                ),
                                items: [
                                  for (final type
                                      in TeamMemberAccountType.values)
                                    DropdownMenuItem(
                                      value: type,
                                      child: Text(type.label),
                                    ),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => _accountType = value);
                                  }
                                },
                              );
                          final accountHolderTypeField =
                              DropdownButtonFormField<
                                TeamMemberAccountHolderType
                              >(
                                key: const Key('team_form_account_holder_type'),
                                initialValue: _accountHolderType,
                                decoration: const InputDecoration(
                                  labelText: 'Tipo de titular',
                                ),
                                items: [
                                  for (final type
                                      in TeamMemberAccountHolderType.values)
                                    DropdownMenuItem(
                                      value: type,
                                      child: Text(type.label),
                                    ),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => _accountHolderType = value);
                                  }
                                },
                              );

                          if (constraints.maxWidth >= 640) {
                            return Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: bankField),
                                    const SizedBox(width: 16),
                                    Expanded(child: agencyField),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: accountField),
                                    const SizedBox(width: 16),
                                    Expanded(child: accountTypeField),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                accountHolderTypeField,
                              ],
                            );
                          }
                          return Column(
                            children: [
                              bankField,
                              const SizedBox(height: 16),
                              agencyField,
                              const SizedBox(height: 16),
                              accountField,
                              const SizedBox(height: 16),
                              accountTypeField,
                              const SizedBox(height: 16),
                              accountHolderTypeField,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      TeamImageFormSection(
                        name: _nameController.text.trim(),
                        previewReference: _previewPhotoReference,
                        isBusy: _pickingPhoto || _isSaving,
                        onSelectPhoto: _handleSelectPhoto,
                        onReplacePhoto: _handleSelectPhoto,
                        onRemovePhoto: _handleRemovePhoto,
                      ),
                      const SizedBox(height: 24),
                      _sectionTitle(context, 'AVALIAÇÃO PROFISSIONAL'),
                      const SizedBox(height: 12),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          TeamProfessionalRatingStars(
                            key: const Key('team_form_rating'),
                            rating: _professionalRating,
                            size: 28,
                            onChanged: (value) {
                              setState(() => _professionalRating = value);
                            },
                            onRemove: () {
                              setState(() => _professionalRating = null);
                            },
                          ),
                          TeamProfessionalRatingLabel(
                            rating: _professionalRating,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      AppTextField(
                        key: const Key('team_form_observations'),
                        label: 'Observações',
                        controller: _observationsController,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 24),
                      PrimaryButton(
                        key: const Key('team_form_save'),
                        label: _isEditing ? 'Salvar alterações' : 'Criar',
                        isLoading: _isSaving,
                        onPressed: _onSave,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(
          message: 'Não foi possível carregar as funções.',
          onRetry: () => ref.read(teamRoleProvider.notifier).reload(),
        ),
      ),
    );
  }
}
