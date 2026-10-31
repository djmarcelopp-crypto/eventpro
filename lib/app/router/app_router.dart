import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/agenda/agenda_block_detail_screen.dart';
import '../../features/agenda/agenda_screen.dart';
import '../../features/agenda/models/agenda_block.dart';
import '../../features/agenda/new_agenda_block_screen.dart';
import '../../features/catalog/catalog_item_detail_screen.dart';
import '../../features/catalog/catalog_item_type.dart';
import '../../features/catalog/catalog_screen.dart';
import '../../features/catalog/new_catalog_item_screen.dart';
import '../../features/clients/client_detail_screen.dart';
import '../../features/clients/clients_screen.dart';
import '../../features/clients/new_client_screen.dart';
import '../../features/equipment/equipment_categories_screen.dart';
import '../../features/equipment/equipment_detail_screen.dart';
import '../../features/equipment/equipment_screen.dart';
import '../../features/equipment/new_equipment_screen.dart';
import '../../features/equipment/quote_equipment_screen.dart';
import '../../features/team/new_team_member_screen.dart';
import '../../features/team/quote_team_screen.dart';
import '../../features/team/team_member_detail_screen.dart';
import '../../features/team/team_roles_screen.dart';
import '../../features/team/team_screen.dart';
import '../../features/logistics/new_vehicle_screen.dart';
import '../../features/logistics/quote_vehicles_screen.dart';
import '../../features/logistics/vehicle_detail_screen.dart';
import '../../features/logistics/vehicle_types_screen.dart';
import '../../features/logistics/vehicles_screen.dart';
import '../../features/billing/edit_invoice_screen.dart';
import '../../features/billing/invoice_detail_screen.dart';
import '../../features/billing/invoices_screen.dart';
import '../../features/billing/new_invoice_screen.dart';
import '../../features/billing/quote_invoices_screen.dart';
import '../../features/contracts/contract_clause_library_screen.dart';
import '../../features/contracts/contract_detail_screen.dart';
import '../../features/contracts/contract_editor_screen.dart';
import '../../features/contracts/contract_pdf_preview_screen.dart';
import '../../features/contracts/contract_template_detail_screen.dart';
import '../../features/contracts/contract_templates_screen.dart';
import '../../features/contracts/contracts_screen.dart';
import '../../features/contracts/quote_contracts_screen.dart';
import '../../features/financial/financial_categories_screen.dart';
import '../../features/financial/financial_entry_detail_screen.dart';
import '../../features/financial/financial_screen.dart';
import '../../features/financial/new_financial_entry_screen.dart';
import '../../features/financial/receipts/financial_receipt_preview_screen.dart';
import '../../features/financial/receipts/financial_receipts_screen.dart';
import '../../features/operations/new_operational_lot_screen.dart';
import '../../features/operations/operational_lot_detail_screen.dart';
import '../../features/operations/operational_lots_screen.dart';
import '../../features/quotes/pdf/quote_pdf_preview_screen.dart';
import '../../features/quotes/new_quote_screen.dart';
import '../../features/quotes/pick_proposal_template_screen.dart';
import '../../features/quotes/quote_detail_screen.dart';
import '../../features/quotes/quotes_screen.dart';
import '../../core/feedback/presentation/user_feedback_list_screen.dart';
import '../../features/settings/company_profile_screen.dart';
import '../../features/settings/providers/company_profile_provider.dart';
import '../../features/settings/utils/company_profile_presenter.dart';
import '../../features/settings/settings_screen.dart';
// IMG-1 — gravação em disco da imagem gerada no chat (mesma infraestrutura da
// visualização premium). O provider é do módulo de imagem.
import '../../features/visual_preview/providers/visual_preview_providers.dart';
import '../login_screen.dart';
import '../splash_screen.dart';
import '../../core/navigation/app_shell.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/assistant/presentation/play/play_page.dart';
import '../../features/whatsapp/whatsapp_screen.dart';
import '../../features/visual_preview/visual_preview_screen.dart';
import '../../features/visual_preview/visual_preview_detail_screen.dart';
import '../providers/play_ai_consent_destination_provider.dart';
import '../providers/agent_core_provider.dart';
import '../providers/play_agenda_action_provider.dart';
import '../providers/play_local_photo_provider.dart';
import '../providers/play_local_speech_provider.dart';
import '../providers/play_voice_output_provider.dart';
import '../providers/play_model_context_provider.dart';
import '../providers/play_module_query_provider.dart';
import '../providers/play_quote_summary_provider.dart';
import '../providers/play_revenue_forecast_provider.dart';

abstract class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const dashboard = '/dashboard';
  static const assistant = '/assistant';
  static const whatsapp = '/whatsapp';
  static const visualPreview = '/visual-preview';
  static const clients = '/clients';
  static const catalog = '/catalog';
  static const quotes = '/quotes';
  static const quotesNew = '/quotes/new';
  static const quotesFeedback = '/quotes/feedback';
  static const proposalType = '/quotes/proposal-type';

  static String quotesDetail(String id) => '$quotes/$id';

  static String quotesEdit(String id) => '$quotes/$id/edit';

  static String quotesPdf(String id) => '$quotes/$id/pdf';

  static String quotesEquipment(String id) => '$quotes/$id/equipment';

  static String quotesTeam(String id) => '$quotes/$id/team';

  static String quotesVehicles(String id) => '$quotes/$id/vehicles';

  static String quotesContracts(String id) => '$quotes/$id/contracts';

  static String quotesInvoices(String id) => '$quotes/$id/invoices';
  static const catalogNew = '/catalog/new';

  static String catalogDetail(String id) => '$catalog/$id';

  static String catalogEdit(String id) => '$catalog/$id/edit';
  static const clientsNew = '/clients/new';

  static String clientsDetail(String id) => '$clients/$id';

  static String clientsEdit(String id) => '$clients/$id/edit';
  static const settings = '/settings';
  static const settingsCompany = '/settings/company';

  static String visualPreviewDetail(String id) => '$visualPreview/$id';

  static const agenda = '/agenda';
  static const agendaNew = '/agenda/new';

  static String agendaDetail(String id) => '$agenda/$id';

  static String agendaEdit(String id) => '$agenda/$id/edit';

  static const financial = '/financial';
  static const financialNew = '/financial/new';
  static const financialCategories = '/financial/categories';
  static const financialReceipts = '/financial/receipts';

  static String financialDetail(String id) => '$financial/$id';

  static String financialEdit(String id) => '$financial/$id/edit';

  /// Pré-visualização de um recibo. A via pode ser fixada por query string para
  /// reabrir uma emissão específica do histórico.
  static String financialReceiptPreview(
    String id, {
    int? copyNumber,
    DateTime? issuedAt,
  }) {
    final base = '$financialReceipts/$id';
    if (copyNumber == null || issuedAt == null) {
      return base;
    }
    return '$base?via=$copyNumber&emitida=${issuedAt.toUtc().toIso8601String()}';
  }

  static const equipment = '/equipment';
  static const equipmentNew = '/equipment/new';
  static const equipmentCategories = '/equipment/categories';

  static String equipmentDetail(String id) => '$equipment/$id';

  static String equipmentEdit(String id) => '$equipment/$id/edit';

  static const team = '/team';
  static const teamNew = '/team/new';
  static const teamRoles = '/team/roles';

  static String teamDetail(String id) => '$team/$id';

  static String teamEdit(String id) => '$team/$id/edit';

  static const vehicles = '/vehicles';
  static const vehiclesNew = '/vehicles/new';
  static const vehicleTypes = '/vehicles/types';

  static String vehicleDetail(String id) => '$vehicles/$id';

  static String vehicleEdit(String id) => '$vehicles/$id/edit';

  static const contracts = '/contracts';
  static const contractTemplates = '/contracts/templates';
  static const contractClauseLibrary = '/contracts/clauses';

  static String contractDetail(String id) => '$contracts/$id';

  static String contractEditor(String id) => '$contracts/$id/edit';

  static String contractPdf(String id) => '$contracts/$id/pdf';

  static String contractTemplateDetail(String? id) =>
      id == null ? '$contractTemplates/new' : '$contractTemplates/$id';

  static const invoices = '/invoices';
  static const invoicesNew = '/invoices/new';

  static String invoiceDetail(String id) => '$invoices/$id';

  /// Edição de faturamento em rascunho (`/invoices/:id/edit`).
  static String invoiceEdit(String id) => '$invoices/$id/edit';

  /// Lote Operacional (FASE 3D): rotas mínimas para integração.
  static const operationsLots = '/operations/lots';

  static String operationsLotDetail(String id) => '$operationsLots/$id';

  /// Lote Operacional (FASE 3E): criação a partir de orçamento aprovado.
  static const operationsLotNew = '$operationsLots/new';

  /// Lote Operacional (FASE 5): criação a partir do orçamento aprovado com o
  /// `quoteId` já informado — a tela abre direto na confirmação de dados.
  static String operationsLotNewWithQuote(String quoteId) =>
      '$operationsLots/new?quoteId=$quoteId';
}

abstract class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: AppRoutes.splash,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.assistant,
            builder: (context, state) => Consumer(
              builder: (context, ref, _) {
                final quoteSummaryPort = ref.watch(
                  playQuoteSummaryPortProvider,
                );
                final aiConsentDestination = ref.watch(
                  playAiConsentDestinationProvider,
                );
                // Saudação curta com o nome já cadastrado (representante legal,
                // ou nome fantasia) — somente leitura, nenhuma regra nova.
                final greetingName = CompanyProfilePresenter.greetingName(
                  ref.watch(companyProfileProvider),
                );
                return PlayPage(
                  // C5.4 (PO decision) — activate the real DeepSeek reply on
                  // the PLAY visual route, keeping C4 as safe fallback. No
                  // visual surface is touched: the reply text is the only
                  // behavior change.
                  // C5.5 (PO decision) — the normal conversation is a single
                  // chat screen: diagnostic surfaces stay off in production
                  // (confidence/evidence/brief/traceability/debug cards are
                  // preserved for tests via canPlayDiagnosticSurfaces).
                  // FASE 4F — uma única fonte de capabilities. A rota mantinha
                  // a sua própria lista e ficou para trás quando a escrita do
                  // orçamento foi ligada no Agent Core: o cérebro tinha a
                  // ferramenta, mas a superfície que hospeda a conversa não.
                  // Divergir as duas listas é o que permite um fluxo "existir"
                  // no catálogo e nunca acontecer na interface — agora a rota
                  // usa exatamente `agentCoreCapabilities`.
                  capabilities: agentCoreCapabilities,
                  quoteSummaryPort: quoteSummaryPort,
                  revenueForecastPort: ref.watch(
                    playRevenueForecastPortProvider,
                  ),
                  moduleQueryPort: ref.watch(playModuleQueryPortProvider),
                  agendaTools: ref.watch(playAgendaToolsProvider),
                  agendaActions: ref.watch(playAgendaActionPortProvider),
                  // FASE 1 — Agent Core (tool calling + reasoning loop). Command
                  // turns are answered by the agent; read turns keep the
                  // existing pipeline while the migration rolls out.
                  agentCore: ref.watch(agentCoreBridgeProvider),
                  aiConsentDestination: aiConsentDestination,
                  modelOrchestrator: ref.watch(playModelOrchestratorProvider),
                  photoPicker: ref.watch(playLocalPhotoPickerProvider),
                  photoStore: ref.watch(playLocalPhotoStoreProvider),
                  photoIngest: ref.watch(playLocalPhotoIngestProvider),
                  photoIdGenerator: ref.watch(
                    playLocalPhotoIdGeneratorProvider,
                  ),
                  speechPort: ref.watch(playLocalSpeechPortProvider),
                  voiceOutput: ref.watch(playVoiceOutputProvider),
                  generatedImageInbox: ref.watch(
                    playGeneratedImageInboxProvider,
                  ),
                  generatedImageSaver: ref.watch(
                    playGeneratedImageSaverProvider,
                  ),
                  userName: greetingName,
                );
              },
            ),
          ),
          GoRoute(
            path: AppRoutes.whatsapp,
            builder: (context, state) => const WhatsAppScreen(),
          ),
          GoRoute(
            path: AppRoutes.visualPreview,
            builder: (context, state) => const VisualPreviewScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => VisualPreviewDetailScreen(
                  quoteId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.catalog,
            builder: (context, state) => const CatalogScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => NewCatalogItemScreen(
                  initialType: state.extra is CatalogItemType
                      ? state.extra as CatalogItemType
                      : null,
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => CatalogItemDetailScreen(
                  itemId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => NewCatalogItemScreen(
                      itemId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.quotes,
            builder: (context, state) => const QuotesScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NewQuoteScreen(),
              ),
              GoRoute(
                path: 'feedback',
                builder: (context, state) => const UserFeedbackListScreen(),
              ),
              GoRoute(
                path: 'proposal-type',
                builder: (context, state) => const PickProposalTemplateScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    QuoteDetailScreen(quoteId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) =>
                        NewQuoteScreen(quoteId: state.pathParameters['id']),
                  ),
                  GoRoute(
                    path: 'pdf',
                    builder: (context, state) => QuotePdfPreviewScreen(
                      quoteId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'equipment',
                    builder: (context, state) => QuoteEquipmentScreen(
                      quoteId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'team',
                    builder: (context, state) =>
                        QuoteTeamScreen(quoteId: state.pathParameters['id']!),
                  ),
                  GoRoute(
                    path: 'vehicles',
                    builder: (context, state) => QuoteVehiclesScreen(
                      quoteId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'contracts',
                    builder: (context, state) => QuoteContractsScreen(
                      quoteId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'invoices',
                    builder: (context, state) => QuoteInvoicesScreen(
                      quoteId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.clients,
            builder: (context, state) => const ClientsScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NewClientScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    ClientDetailScreen(clientId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) =>
                        NewClientScreen(clientId: state.pathParameters['id']),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (context, state) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'company',
                builder: (context, state) => const CompanyProfileScreen(),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.agenda,
            builder: (context, state) => const AgendaScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => NewAgendaBlockScreen(
                  // PLAY FINAL v1.2 §2 — DUPLICAR: prefilled source para abrir
                  // em modo edição e salvar como novo compromisso.
                  duplicateSource: state.extra is AgendaBlock
                      ? (state.extra as AgendaBlock)
                      : null,
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => AgendaBlockDetailScreen(
                  blockId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => NewAgendaBlockScreen(
                      blockId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.financial,
            builder: (context, state) => const FinancialScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NewFinancialEntryScreen(),
              ),
              GoRoute(
                path: 'categories',
                builder: (context, state) => const FinancialCategoriesScreen(),
              ),
              GoRoute(
                path: 'receipts',
                builder: (context, state) => const FinancialReceiptsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) {
                      final copyNumber = int.tryParse(
                        state.uri.queryParameters['via'] ?? '',
                      );
                      final issuedAt = DateTime.tryParse(
                        state.uri.queryParameters['emitida'] ?? '',
                      );
                      return FinancialReceiptPreviewScreen(
                        receiptId: state.pathParameters['id']!,
                        copyNumber: copyNumber,
                        issuedAt: issuedAt?.toLocal(),
                      );
                    },
                  ),
                ],
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => FinancialEntryDetailScreen(
                  entryId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => NewFinancialEntryScreen(
                      entryId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.equipment,
            builder: (context, state) => const EquipmentScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NewEquipmentScreen(),
              ),
              GoRoute(
                path: 'categories',
                builder: (context, state) => const EquipmentCategoriesScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => EquipmentDetailScreen(
                  equipmentId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => NewEquipmentScreen(
                      equipmentId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.team,
            builder: (context, state) => const TeamScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NewTeamMemberScreen(),
              ),
              GoRoute(
                path: 'roles',
                builder: (context, state) => const TeamRolesScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => TeamMemberDetailScreen(
                  memberId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => NewTeamMemberScreen(
                      memberId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.vehicles,
            builder: (context, state) => const VehiclesScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NewVehicleScreen(),
              ),
              GoRoute(
                path: 'types',
                builder: (context, state) => const VehicleTypesScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    VehicleDetailScreen(vehicleId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) =>
                        NewVehicleScreen(vehicleId: state.pathParameters['id']),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.contracts,
            builder: (context, state) => const ContractsScreen(),
            routes: [
              GoRoute(
                path: 'templates',
                builder: (context, state) => const ContractTemplatesScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) =>
                        const ContractTemplateDetailScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => ContractTemplateDetailScreen(
                      templateId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'clauses',
                builder: (context, state) =>
                    const ContractClauseLibraryScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => ContractDetailScreen(
                  contractId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => ContractEditorScreen(
                      contractId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'pdf',
                    builder: (context, state) => ContractPdfPreviewScreen(
                      contractId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.invoices,
            builder: (context, state) => const InvoicesScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) {
                  final quoteId = state.uri.queryParameters['quoteId'];
                  return NewInvoiceScreen(initialQuoteId: quoteId);
                },
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    InvoiceDetailScreen(invoiceId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => EditInvoiceScreen(
                      invoiceId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.operationsLots,
            builder: (context, state) => const OperationalLotsScreen(),
            routes: [
              GoRoute(
                path: 'new',
                // Non-opaque page: keeps the list route's tickers alive while the
                // form is open, so a provider refresh (lot created) is delivered
                // normally instead of being replayed when the route below resumes
                // mid-transition (which would flush a provider during build).
                pageBuilder: (context, state) => CustomTransitionPage(
                  opaque: false,
                  transitionDuration: const Duration(milliseconds: 220),
                  reverseTransitionDuration: const Duration(milliseconds: 220),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) {
                        final curved = CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        );
                        return FadeTransition(opacity: curved, child: child);
                      },
                  child: NewOperationalLotScreen(
                    initialQuoteId: state.uri.queryParameters['quoteId'],
                  ),
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => OperationalLotDetailScreen(
                  lotId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
