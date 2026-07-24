import '../domain/tools/assistant_tool.dart';
import '../domain/tools/assistant_tool_port.dart';
import '../domain/tools/assistant_tool_request.dart';
import '../domain/tools/assistant_tool_types.dart';

/// Deterministic mock tool executor (AI-028 CP-6).
///
/// No DB, HTTP, APIs, or state mutation — returns structured facts only.
class LocalMockToolExecutor implements AssistantToolPort {
  LocalMockToolExecutor({
    this.engineId = defaultEngineId,
    AssistantToolObserver? observer,
    DateTime Function()? clock,
  }) : _observer = observer ?? const NoopAssistantToolObserver(),
       _clock = clock ?? DateTime.now;

  static const defaultEngineId = 'local.mock.tools';

  final String engineId;
  final AssistantToolObserver _observer;
  final DateTime Function() _clock;

  static final catalog = <AssistantTool>[
    AssistantTool(
      id: const AssistantToolId('findCustomer'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.findCustomer},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Find Customer',
        description: 'Mock customer lookup',
        priority: 10,
        tags: ['customer', 'cliente'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('findEvent'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.findEvent},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Find Event',
        priority: 9,
        tags: ['event', 'evento'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('findQuote'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.findQuote},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Find Quote',
        priority: 8,
        tags: ['quote', 'orcamento'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('findContract'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.findContract},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Find Contract',
        priority: 7,
        tags: ['contract', 'contrato'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('findSupplier'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.findSupplier},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Find Supplier',
        priority: 6,
        tags: ['supplier', 'fornecedor'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('createReminder'),
      category: AssistantToolCategory.reminder,
      capabilities: const {AssistantToolCapability.createReminder},
      parameters: const [
        AssistantToolParameter(name: 'text', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Create Reminder',
        priority: 5,
        tags: ['reminder'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('openWorkflow'),
      category: AssistantToolCategory.workflow,
      capabilities: const {AssistantToolCapability.openWorkflow},
      parameters: const [
        AssistantToolParameter(
          name: 'workflowId',
          type: 'string',
          required: true,
        ),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Open Workflow',
        priority: 4,
        tags: ['workflow'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('customer.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.customerSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Customer Search',
        description: 'INT-001 customer.search',
        priority: 11,
        tags: ['customer', 'cliente', 'int-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('customer.create'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.customerCreate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Customer Create',
        priority: 3,
        tags: ['customer', 'int-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('customer.update'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.customerUpdate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Customer Update',
        priority: 3,
        tags: ['customer', 'int-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('customer.history'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.customerHistory},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Customer History',
        priority: 8,
        tags: ['customer', 'int-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('customer.contracts'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.customerContracts},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Customer Contracts',
        priority: 7,
        tags: ['customer', 'int-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('customer.financial'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.customerFinancial},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Customer Financial',
        priority: 6,
        tags: ['customer', 'int-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.eventSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Search',
        priority: 11,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.create'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.eventCreate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Create',
        priority: 3,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.update'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.eventUpdate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Update',
        priority: 3,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.cancel'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.eventCancel},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Cancel',
        priority: 2,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.timeline'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.eventTimeline},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Timeline',
        priority: 8,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.resources'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.eventResources},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Resources',
        priority: 8,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.checklist'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.eventChecklist},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Checklist',
        priority: 7,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('event.financial'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.eventFinancial},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Event Financial',
        priority: 6,
        tags: ['event', 'int-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.contractSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract Search',
        priority: 11,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.create'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.contractCreate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract Create',
        priority: 3,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.update'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.contractUpdate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract Update',
        priority: 3,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.cancel'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.contractCancel},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract Cancel',
        priority: 2,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.status'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.contractStatus},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract Status',
        priority: 9,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.history'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.contractHistory},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract History',
        priority: 8,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.attachments'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.contractAttachments},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract Attachments',
        priority: 7,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('contract.signatures'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.contractSignatures},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Contract Signatures',
        priority: 7,
        tags: ['contract', 'int-003'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.budgetSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget Search',
        priority: 11,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.create'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.budgetCreate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget Create',
        priority: 3,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.update'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.budgetUpdate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget Update',
        priority: 3,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.approve'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.budgetApprove},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget Approve',
        priority: 2,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.reject'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.budgetReject},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget Reject',
        priority: 2,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.items'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.budgetItems},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget Items',
        priority: 8,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.totals'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.budgetTotals},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget Totals',
        priority: 8,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('budget.history'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.budgetHistory},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Budget History',
        priority: 7,
        tags: ['budget', 'int-004'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.equipmentSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Search',
        priority: 11,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.reserve'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.equipmentReserve},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Reserve',
        priority: 3,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.release'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.equipmentRelease},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Release',
        priority: 3,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.availability'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.equipmentAvailability},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Availability',
        priority: 10,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.reservations'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.equipmentReservations},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Reservations',
        priority: 8,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.maintenance'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.equipmentMaintenance},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Maintenance',
        priority: 7,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.history'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.equipmentHistory},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment History',
        priority: 7,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.location'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.equipmentLocation},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Location',
        priority: 8,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('equipment.kit'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.equipmentKit},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Equipment Kit',
        priority: 7,
        tags: ['equipment', 'int-005'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.scheduleSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Search',
        priority: 11,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.create'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.scheduleCreate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Create',
        priority: 3,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.update'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.scheduleUpdate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Update',
        priority: 3,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.cancel'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.scheduleCancel},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Cancel',
        priority: 2,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.daily'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.scheduleDaily},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Daily',
        priority: 10,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.weekly'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.scheduleWeekly},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Weekly',
        priority: 9,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.team'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.scheduleTeam},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Team',
        priority: 8,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.resources'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.scheduleResources},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Resources',
        priority: 8,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('schedule.conflicts'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.scheduleConflicts},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Schedule Conflicts',
        priority: 9,
        tags: ['schedule', 'int-006'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.financialSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Search',
        priority: 11,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.receivable'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.financialReceivable},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Receivable',
        priority: 9,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.payable'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.financialPayable},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Payable',
        priority: 9,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.cashflow'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.financialCashflow},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Cashflow',
        priority: 8,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.summary'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.financialSummary},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Summary',
        priority: 8,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.indicators'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.financialIndicators},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Indicators',
        priority: 7,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.overdue'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.financialOverdue},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Overdue',
        priority: 9,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.payment'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.financialPayment},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Payment',
        priority: 3,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('financial.receipt'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.financialReceipt},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Financial Receipt',
        priority: 3,
        tags: ['financial', 'int-007'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.logisticsSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Search',
        priority: 5,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.schedule'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.logisticsSchedule},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Schedule',
        priority: 4,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.vehicles'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.logisticsVehicles},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Vehicles',
        priority: 4,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.drivers'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.logisticsDrivers},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Drivers',
        priority: 4,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.routes'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.logisticsRoutes},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Routes',
        priority: 4,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.loading'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.logisticsLoading},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Loading Checklist',
        priority: 4,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.unloading'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.logisticsUnloading},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Unloading Checklist',
        priority: 4,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.status'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.logisticsStatus},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Delivery Status',
        priority: 4,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('logistics.updateStatus'),
      category: AssistantToolCategory.write,
      capabilities: const {AssistantToolCapability.logisticsUpdateStatus},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Logistics Update Status',
        priority: 3,
        tags: ['logistics', 'int-008'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.dashboard'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsDashboard},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Dashboard',
        priority: 5,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.overview'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsOverview},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Overview',
        priority: 5,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.financial'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsFinancial},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Financial KPIs',
        priority: 4,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.sales'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsSales},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Sales KPIs',
        priority: 4,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.operations'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsOperations},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Operations KPIs',
        priority: 4,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.equipment'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsEquipment},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Equipment KPIs',
        priority: 4,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.team'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsTeam},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Team KPIs',
        priority: 4,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.alerts'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsAlerts},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Alerts',
        priority: 4,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('analytics.insights'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.analyticsInsights},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Analytics Insights',
        priority: 4,
        tags: ['analytics', 'int-009'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('cross.business'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.crossBusiness},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Cross Business Health',
        priority: 5,
        tags: ['cross-domain', 'int-010'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('cross.events'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.crossEvents},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Cross Event Overview',
        priority: 5,
        tags: ['cross-domain', 'int-010'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('cross.customers'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.crossCustomers},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Cross Customer Overview',
        priority: 4,
        tags: ['cross-domain', 'int-010'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('cross.contracts'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.crossContracts},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Cross Contract Risk',
        priority: 4,
        tags: ['cross-domain', 'int-010'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('cross.equipment'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.crossEquipment},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Cross Equipment Analysis',
        priority: 4,
        tags: ['cross-domain', 'int-010'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('cross.schedule'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.crossSchedule},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Cross Schedule Analysis',
        priority: 4,
        tags: ['cross-domain', 'int-010'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('cross.search'),
      category: AssistantToolCategory.lookup,
      capabilities: const {AssistantToolCapability.crossSearch},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Cross Domain Search',
        priority: 5,
        tags: ['cross-domain', 'int-010'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.create'),
      category: AssistantToolCategory.workflow,
      capabilities: const {AssistantToolCapability.workflowCreate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Create Complete Event',
        priority: 5,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.prepare'),
      category: AssistantToolCategory.workflow,
      capabilities: const {AssistantToolCapability.workflowPrepare},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Prepare Event',
        priority: 5,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.close'),
      category: AssistantToolCategory.workflow,
      capabilities: const {AssistantToolCapability.workflowClose},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Close Event',
        priority: 4,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.proposal'),
      category: AssistantToolCategory.workflow,
      capabilities: const {AssistantToolCapability.workflowProposal},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Complete Proposal',
        priority: 4,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.contract'),
      category: AssistantToolCategory.workflow,
      capabilities: const {AssistantToolCapability.workflowContract},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Contract',
        priority: 4,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.financial'),
      category: AssistantToolCategory.workflow,
      capabilities: const {AssistantToolCapability.workflowFinancial},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Financial Closing',
        priority: 4,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.checklist'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.workflowChecklist},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Event Checklist',
        priority: 4,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('workflow.readiness'),
      category: AssistantToolCategory.read,
      capabilities: const {AssistantToolCapability.workflowReadiness},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Event Readiness',
        priority: 4,
        tags: ['workflow-automation', 'int-011'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.plan'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safePlan},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Build Plan',
        priority: 5,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.validate'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safeValidate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Validate',
        priority: 5,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.dryrun'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safeDryRun},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Dry Run',
        priority: 5,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.confirm'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safeConfirm},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Confirm',
        priority: 4,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.execute'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safeExecute},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Execute',
        priority: 3,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.cancel'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safeCancel},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Cancel',
        priority: 4,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.retry'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safeRetry},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Retry',
        priority: 4,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.medium,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('safe.compensate'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.safeCompensate},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: true),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Safe Compensate',
        priority: 3,
        tags: ['safe-action', 'int-012'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.write},
        risk: AssistantToolRisk.high,
        requiresConfirmation: true,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.voiceStatus'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantVoiceStatus},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Voice Status Stub',
        priority: 4,
        tags: ['voice-response', 'int-017'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.session'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantSession},
      parameters: const [
        AssistantToolParameter(
          name: 'sessionId',
          type: 'string',
          required: false,
        ),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Conversation Session',
        priority: 4,
        tags: ['conversation-memory', 'int-018'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.context'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantContext},
      parameters: const [
        AssistantToolParameter(
          name: 'sessionId',
          type: 'string',
          required: false,
        ),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Conversation Context',
        priority: 4,
        tags: ['conversation-memory', 'int-018'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.memory'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMemory},
      parameters: const [
        AssistantToolParameter(
          name: 'sessionId',
          type: 'string',
          required: false,
        ),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Conversation Memory (Session)',
        priority: 4,
        tags: ['conversation-memory', 'int-018'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.history'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantHistory},
      parameters: const [
        AssistantToolParameter(
          name: 'sessionId',
          type: 'string',
          required: false,
        ),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Conversation History',
        priority: 4,
        tags: ['conversation-memory', 'int-018'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.references'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantReferences},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
        AssistantToolParameter(
          name: 'sessionId',
          type: 'string',
          required: false,
        ),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Conversation References',
        priority: 4,
        tags: ['conversation-memory', 'int-018'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.dailyBrief'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantDailyBrief},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Executive Daily Brief',
        priority: 4,
        tags: ['daily-brief', 'int-019'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.executiveSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantExecutiveSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Executive Summary',
        priority: 4,
        tags: ['daily-brief', 'int-019'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.briefRecommendations'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantBriefRecommendations,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Brief Recommendations',
        priority: 4,
        tags: ['daily-brief', 'int-019'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.today'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantToday},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Today Overview',
        priority: 4,
        tags: ['daily-brief', 'int-019'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.operationsToday'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantOperationsToday},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operations Today',
        priority: 4,
        tags: ['daily-brief', 'int-019'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.monitor'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMonitor},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Business Monitoring',
        priority: 4,
        tags: ['business-monitoring', 'int-020'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.alerts'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantAlerts},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Monitoring Alerts',
        priority: 4,
        tags: ['business-monitoring', 'int-020'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.monitorStatus'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMonitorStatus},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Monitoring Status',
        priority: 4,
        tags: ['business-monitoring', 'int-020'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.monitorRules'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMonitorRules},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Monitoring Rules',
        priority: 4,
        tags: ['business-monitoring', 'int-020'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.todayAlerts'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantTodayAlerts},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Today Alerts',
        priority: 4,
        tags: ['business-monitoring', 'int-020'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.explain'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantExplain},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Explain Business Reasoning',
        priority: 4,
        tags: ['business-explanations', 'int-021'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.why'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantWhy},
      parameters: const [
        AssistantToolParameter(name: 'query', type: 'string', required: false),
      ],
      metadata: const AssistantToolMetadata(
        label: 'Why Recommendation',
        priority: 4,
        tags: ['business-explanations', 'int-021'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.evidence'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantEvidence},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Explanation Evidence',
        priority: 4,
        tags: ['business-explanations', 'int-021'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.reasoning'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantReasoning},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Explanation Reasoning',
        priority: 4,
        tags: ['business-explanations', 'int-021'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.confidence'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantConfidence},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Explanation Confidence',
        priority: 4,
        tags: ['business-explanations', 'int-021'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.patterns'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPatterns},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Business Patterns',
        priority: 4,
        tags: ['business-patterns', 'int-022'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.patternHistory'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPatternHistory},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Pattern History',
        priority: 4,
        tags: ['business-patterns', 'int-022'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.recurrence'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantRecurrence},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Pattern Recurrence',
        priority: 4,
        tags: ['business-patterns', 'int-022'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.patternSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPatternSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Pattern Summary',
        priority: 4,
        tags: ['business-patterns', 'int-022'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.patternsToday'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPatternsToday},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Patterns Today',
        priority: 4,
        tags: ['business-patterns', 'int-022'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.draft'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantDraft},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Create Draft Action',
        priority: 4,
        tags: ['draft-actions', 'int-024'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.preview'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPreview},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Preview Draft',
        priority: 4,
        tags: ['draft-actions', 'int-024'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.validateDraft'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantValidateDraft},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Validate Draft',
        priority: 4,
        tags: ['draft-actions', 'int-024'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.confirmation'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantConfirmation},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Draft Confirmation Gate',
        priority: 4,
        tags: ['draft-actions', 'int-024'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.pendingDrafts'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPendingDrafts},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Pending Drafts',
        priority: 4,
        tags: ['draft-actions', 'int-024'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.plan'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPlan},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Execution Plan',
        priority: 4,
        tags: ['execution-planning', 'int-025'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.goal'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantGoal},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Goal Interpreter',
        priority: 4,
        tags: ['execution-planning', 'int-025'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.planSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPlanSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Plan Summary',
        priority: 4,
        tags: ['execution-planning', 'int-025'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.nextStep'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantNextStep},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Next Plan Step',
        priority: 4,
        tags: ['execution-planning', 'int-025'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.executionPlan'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantExecutionPlan},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Full Execution Plan',
        priority: 4,
        tags: ['execution-planning', 'int-025'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.workingContext'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantWorkingContext},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Working Context',
        priority: 4,
        tags: ['conversation-context', 'int-026'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.resume'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantResume},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Resume Operational Context',
        priority: 4,
        tags: ['conversation-context', 'int-026'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.contextSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantContextSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Context Summary',
        priority: 4,
        tags: ['conversation-context', 'int-026'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.pending'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPending},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Pending Context Items',
        priority: 4,
        tags: ['conversation-context', 'int-026'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.clearContext'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantClearContext},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Clear Operational Context',
        priority: 4,
        tags: ['conversation-context', 'int-026'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.explainPlan'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantExplainPlan},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Explain Execution Plan',
        priority: 4,
        tags: ['decision-engine', 'int-027'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.whyPlan'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantWhyPlan},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Why This Plan',
        priority: 4,
        tags: ['decision-engine', 'int-027'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.planEvidence'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPlanEvidence},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Plan Evidence',
        priority: 4,
        tags: ['decision-engine', 'int-027'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.planConfidence'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPlanConfidence},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Plan Confidence',
        priority: 4,
        tags: ['decision-engine', 'int-027'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.planReasoning'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPlanReasoning},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Plan Reasoning',
        priority: 4,
        tags: ['decision-engine', 'int-027'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.safeAction'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantSafeAction},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Safe Action Orchestrate',
        priority: 4,
        tags: ['safe-action-orchestration', 'int-028'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.reviewAction'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantReviewAction},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Review Safe Action',
        priority: 4,
        tags: ['safe-action-orchestration', 'int-028'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.approveAction'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantApproveAction},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Approve Safe Action',
        priority: 4,
        tags: ['safe-action-orchestration', 'int-028'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.rejectAction'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantRejectAction},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Reject Safe Action',
        priority: 4,
        tags: ['safe-action-orchestration', 'int-028'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.pendingActions'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantPendingActions},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Pending Safe Actions',
        priority: 4,
        tags: ['safe-action-orchestration', 'int-028'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.workflow'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantWorkflow},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Workflow',
        priority: 4,
        tags: ['operational-workflow', 'int-029'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.workflowSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantWorkflowSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Summary',
        priority: 4,
        tags: ['operational-workflow', 'int-029'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.workflowStatus'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantWorkflowStatus},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Status',
        priority: 4,
        tags: ['operational-workflow', 'int-029'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.nextWorkflowStep'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantNextWorkflowStep},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Next Workflow Step',
        priority: 4,
        tags: ['operational-workflow', 'int-029'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.cancelWorkflow'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantCancelWorkflow},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Cancel Workflow',
        priority: 4,
        tags: ['operational-workflow', 'int-029'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.timeline'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantTimeline},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Timeline',
        priority: 4,
        tags: ['operational-timeline', 'int-030'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.timelineSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantTimelineSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Timeline Summary',
        priority: 4,
        tags: ['operational-timeline', 'int-030'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.lastActivity'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantLastActivity},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Last Timeline Activity',
        priority: 4,
        tags: ['operational-timeline', 'int-030'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.workflowHistory'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantWorkflowHistory},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Workflow Timeline History',
        priority: 4,
        tags: ['operational-timeline', 'int-030'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.timelineEvents'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantTimelineEvents},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Timeline Events',
        priority: 4,
        tags: ['operational-timeline', 'int-030'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.operationalSession'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantOperationalSession},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Session',
        priority: 4,
        tags: ['operational-session', 'int-031'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.sessionSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantSessionSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Session Summary',
        priority: 4,
        tags: ['operational-session', 'int-031'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.sessionStatus'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantSessionStatus},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Session Status',
        priority: 4,
        tags: ['operational-session', 'int-031'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.resumeSession'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantResumeSession},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Resume Operational Session',
        priority: 4,
        tags: ['operational-session', 'int-031'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.closeSession'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantCloseSession},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Close Operational Session',
        priority: 4,
        tags: ['operational-session', 'int-031'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.operationalMemory'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantOperationalMemory},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Memory',
        priority: 4,
        tags: ['operational-memory', 'int-032'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.memorySummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMemorySummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Memory Summary',
        priority: 4,
        tags: ['operational-memory', 'int-032'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.findMemory'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantFindMemory},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Find Operational Memory',
        priority: 4,
        tags: ['operational-memory', 'int-032'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.clearMemory'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantClearMemory},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Clear Operational Memory',
        priority: 4,
        tags: ['operational-memory', 'int-032'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.memoryStatus'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMemoryStatus},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Memory Status',
        priority: 4,
        tags: ['operational-memory', 'int-032'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.operationalRecommendations'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantOperationalRecommendations,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Recommendations',
        priority: 4,
        tags: ['operational-recommendations', 'int-033'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.recommendationSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantRecommendationSummary,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Recommendation Summary',
        priority: 4,
        tags: ['operational-recommendations', 'int-033'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.acceptRecommendation'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantAcceptRecommendation,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Accept Recommendation',
        priority: 4,
        tags: ['operational-recommendations', 'int-033'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.dismissRecommendation'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantDismissRecommendation,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Dismiss Recommendation',
        priority: 4,
        tags: ['operational-recommendations', 'int-033'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.findRecommendation'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantFindRecommendation},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Find Recommendation',
        priority: 4,
        tags: ['operational-recommendations', 'int-033'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.operationalInsights'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantOperationalInsights,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Insights',
        priority: 4,
        tags: ['operational-insights', 'int-034'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.insightSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantInsightSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Insight Summary',
        priority: 4,
        tags: ['operational-insights', 'int-034'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.findInsight'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantFindInsight},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Find Insight',
        priority: 4,
        tags: ['operational-insights', 'int-034'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.dismissInsight'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantDismissInsight},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Dismiss Insight',
        priority: 4,
        tags: ['operational-insights', 'int-034'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.refreshInsights'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantRefreshInsights},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Refresh Insights',
        priority: 4,
        tags: ['operational-insights', 'int-034'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.operationalIntelligence'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantOperationalIntelligence,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Intelligence',
        priority: 4,
        tags: ['operational-intelligence', 'int-035'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.intelligenceSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantIntelligenceSummary,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Intelligence Summary',
        priority: 4,
        tags: ['operational-intelligence', 'int-035'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.refreshOperationalState'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantRefreshOperationalState,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Refresh Operational State',
        priority: 4,
        tags: ['operational-intelligence', 'int-035'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.operationalStatus'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantOperationalStatus},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Operational Status',
        priority: 4,
        tags: ['operational-intelligence', 'int-035'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.findOperationalState'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantFindOperationalState,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Find Operational State',
        priority: 4,
        tags: ['operational-intelligence', 'int-035'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.commercialContext'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantCommercialContext},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Commercial Context',
        priority: 4,
        tags: ['commercial-copilot', 'feature-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.commercialSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantCommercialSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Commercial Summary',
        priority: 4,
        tags: ['commercial-copilot', 'feature-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.commercialSignals'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantCommercialSignals},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Commercial Signals',
        priority: 4,
        tags: ['commercial-copilot', 'feature-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.commercialRisks'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantCommercialRisks},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Commercial Risks',
        priority: 4,
        tags: ['commercial-copilot', 'feature-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.commercialOpportunities'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantCommercialOpportunities,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Commercial Opportunities',
        priority: 4,
        tags: ['commercial-copilot', 'feature-001'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.multimodalAnalysis'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMultimodalAnalysis},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Multimodal Analysis',
        priority: 4,
        tags: ['multimodal-intelligence', 'feature-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.multimodalSummary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMultimodalSummary},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Multimodal Summary',
        priority: 4,
        tags: ['multimodal-intelligence', 'feature-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.multimodalObservations'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantMultimodalObservations,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Multimodal Observations',
        priority: 4,
        tags: ['multimodal-intelligence', 'feature-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.multimodalRequirements'),
      category: AssistantToolCategory.system,
      capabilities: const {
        AssistantToolCapability.assistantMultimodalRequirements,
      },
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Multimodal Requirements',
        priority: 4,
        tags: ['multimodal-intelligence', 'feature-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.multimodalRisks'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.assistantMultimodalRisks},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'Multimodal Risks',
        priority: 4,
        tags: ['multimodal-intelligence', 'feature-002'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.audio'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'audio',
        description: 'Catalog stub for assistant.audio',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.cache'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'cache',
        description: 'Catalog stub for assistant.cache',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.document'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'document',
        description: 'Catalog stub for assistant.document',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.followup'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'followup',
        description: 'Catalog stub for assistant.followup',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.health'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'health',
        description: 'Catalog stub for assistant.health',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.image'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'image',
        description: 'Catalog stub for assistant.image',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.insights'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'insights',
        description: 'Catalog stub for assistant.insights',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.media'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'media',
        description: 'Catalog stub for assistant.media',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.metrics'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'metrics',
        description: 'Catalog stub for assistant.metrics',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.performance'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'performance',
        description: 'Catalog stub for assistant.performance',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.priority'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'priority',
        description: 'Catalog stub for assistant.priority',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.recommendations'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'recommendations',
        description: 'Catalog stub for assistant.recommendations',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.resilience'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'resilience',
        description: 'Catalog stub for assistant.resilience',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.speak'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'speak',
        description: 'Catalog stub for assistant.speak',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.stopVoice'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'stopVoice',
        description: 'Catalog stub for assistant.stopVoice',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.summary'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'summary',
        description: 'Catalog stub for assistant.summary',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.video'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'video',
        description: 'Catalog stub for assistant.video',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.voice'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'voice',
        description: 'Catalog stub for assistant.voice',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('assistant.voiceSettings'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'voiceSettings',
        description: 'Catalog stub for assistant.voiceSettings',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('data.capabilities'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'capabilities',
        description: 'Catalog stub for data.capabilities',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('data.source'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'source',
        description: 'Catalog stub for data.source',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('data.status'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'status',
        description: 'Catalog stub for data.status',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('data.readiness'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'readiness',
        description: 'Catalog stub for data.readiness',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
    AssistantTool(
      id: const AssistantToolId('data.diagnostics'),
      category: AssistantToolCategory.system,
      capabilities: const {AssistantToolCapability.describe},
      parameters: const [],
      metadata: const AssistantToolMetadata(
        label: 'diagnostics',
        description: 'Catalog stub for data.diagnostics',
        priority: 1,
        tags: const ['catalog'],
      ),
      policy: const AssistantToolPolicy(
        permissions: {AssistantToolPermission.read},
        risk: AssistantToolRisk.low,
      ),
    ),
  ];

  final _byId = {for (final t in catalog) t.id.value: t};

  @override
  bool supports(AssistantToolCapability capability) {
    return catalog.any((t) => t.capabilities.contains(capability));
  }

  @override
  AssistantTool? describe(AssistantToolId toolId) => _byId[toolId.value];

  @override
  Future<AssistantToolHealth> health() async {
    return AssistantToolHealth(
      status: AssistantToolHealthStatus.healthy,
      checkedAt: _clock().toUtc(),
      message: 'local.mock.tools ready',
    );
  }

  @override
  Future<AssistantToolError?> validate(AssistantToolRequest request) async {
    final tool = _byId[request.toolId.value];
    if (tool == null) {
      return AssistantToolError(
        code: AssistantToolErrorCode.unknownTool,
        message: 'Unknown tool: ${request.toolId.value}',
      );
    }
    for (final p in tool.parameters.where((p) => p.required)) {
      final v = request.arguments[p.name];
      if (v == null || v.trim().isEmpty) {
        return AssistantToolError(
          code: AssistantToolErrorCode.invalidParameters,
          message: 'Missing required parameter: ${p.name}',
        );
      }
    }
    if (tool.policy.permissions.contains(AssistantToolPermission.dangerous)) {
      return const AssistantToolError(
        code: AssistantToolErrorCode.permissionDenied,
        message: 'Dangerous tools are not allowed in mock executor',
      );
    }
    return null;
  }

  @override
  Future<AssistantToolResponse> execute(AssistantToolRequest request) async {
    final started = _clock().toUtc();
    final validationError = await validate(request);
    if (validationError != null) {
      final result = AssistantToolResult(
        toolId: request.toolId,
        status: validationError.code == AssistantToolErrorCode.permissionDenied
            ? AssistantToolExecutionStatus.denied
            : AssistantToolExecutionStatus.failed,
        error: validationError,
        confidence: 0,
      );
      final response = AssistantToolResponse(
        request: request,
        result: result,
        metadata: AssistantToolExecutionMetadata(
          startedAt: started,
          finishedAt: _clock().toUtc(),
          latencyMs: 0,
          engineId: engineId,
        ),
      );
      _observe(request, result, started);
      return response;
    }

    final tool = _byId[request.toolId.value]!;
    final query =
        request.arguments['query'] ??
        request.arguments['text'] ??
        request.arguments['workflowId'] ??
        '';
    final result = _deterministicResult(tool, query);
    final finished = _clock().toUtc();
    final response = AssistantToolResponse(
      request: request,
      result: result,
      metadata: AssistantToolExecutionMetadata(
        startedAt: started,
        finishedAt: finished,
        latencyMs: finished.difference(started).inMilliseconds,
        engineId: engineId,
        permission: tool.policy.permissions.first,
      ),
    );
    _observe(request, result, started);
    return response;
  }

  AssistantToolResult _deterministicResult(AssistantTool tool, String query) {
    final id = tool.id.value;
    switch (id) {
      case 'findCustomer':
      case 'customer.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:customer:$query',
          data: {
            'customerId': 'cust-mock-1',
            'name': query.isEmpty ? 'Cliente Mock' : query,
            'tool': tool.id.value,
          },
          references: [
            AssistantToolReference(
              key: 'customer',
              value: 'cust-mock-1',
              kind: 'customer',
            ),
          ],
        );
      case 'customer.create':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:customer.create:$query',
          data: {
            'customerId': 'cust-new-mock',
            'name': query,
            'created': 'true',
          },
        );
      case 'customer.update':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:customer.update:$query',
          data: {'customerId': query, 'updated': 'true'},
        );
      case 'customer.history':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:customer.history:$query',
          data: {'customerId': query, 'interactions': '2'},
        );
      case 'customer.contracts':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:customer.contracts:$query',
          data: {'customerId': query, 'contracts': '1'},
        );
      case 'customer.financial':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:customer.financial:$query',
          data: {
            'customerId': query,
            'openBalance': '2500.0',
            'currency': 'BRL',
          },
        );
      case 'findEvent':
      case 'event.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event:$query',
          data: {
            'eventId': 'evt-mock-1',
            'title': query,
            'tool': tool.id.value,
          },
          references: const [
            AssistantToolReference(
              key: 'event',
              value: 'evt-mock-1',
              kind: 'event',
            ),
          ],
        );
      case 'event.create':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event.create:$query',
          data: {'eventId': 'evt-new-mock', 'title': query, 'created': 'true'},
        );
      case 'event.update':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event.update:$query',
          data: {'eventId': query, 'updated': 'true'},
        );
      case 'event.cancel':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event.cancel:$query',
          data: {'eventId': query, 'status': 'cancelled'},
        );
      case 'event.timeline':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event.timeline:$query',
          data: {'eventId': query, 'items': '2'},
        );
      case 'event.resources':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event.resources:$query',
          data: {'eventId': query, 'resources': '2'},
        );
      case 'event.checklist':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event.checklist:$query',
          data: {'eventId': query, 'items': '3'},
        );
      case 'event.financial':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:event.financial:$query',
          data: {'eventId': query, 'budget': '50000', 'currency': 'BRL'},
        );
      case 'findQuote':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:quote:$query',
          data: {'quoteId': 'q-mock-1'},
          references: const [
            AssistantToolReference(
              key: 'quote',
              value: 'q-mock-1',
              kind: 'quote',
            ),
          ],
        );
      case 'findContract':
      case 'contract.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract:$query',
          data: {
            'contractId': 'c-mock-1',
            'number': 'CTR-2026-001',
            'tool': tool.id.value,
          },
          references: const [
            AssistantToolReference(
              key: 'contract',
              value: 'c-mock-1',
              kind: 'contract',
            ),
          ],
        );
      case 'contract.create':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract.create:$query',
          data: {
            'contractId': 'ctr-new-mock',
            'number': query,
            'created': 'true',
          },
        );
      case 'contract.update':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract.update:$query',
          data: {'contractId': query, 'updated': 'true'},
        );
      case 'contract.cancel':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract.cancel:$query',
          data: {'contractId': query, 'status': 'Cancelled'},
        );
      case 'contract.status':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract.status:$query',
          data: {'contractId': query, 'status': 'Signed'},
        );
      case 'contract.history':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract.history:$query',
          data: {'contractId': query, 'items': '3'},
        );
      case 'contract.attachments':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract.attachments:$query',
          data: {'contractId': query, 'attachments': '2'},
        );
      case 'contract.signatures':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:contract.signatures:$query',
          data: {'contractId': query, 'signatures': '1'},
        );
      case 'budget.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget:$query',
          data: {
            'budgetId': 'orc-mock-1',
            'number': 'ORC-2026-001',
            'tool': tool.id.value,
          },
          references: const [
            AssistantToolReference(
              key: 'budget',
              value: 'orc-mock-1',
              kind: 'budget',
            ),
          ],
        );
      case 'budget.create':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget.create:$query',
          data: {
            'budgetId': 'orc-new-mock',
            'number': query,
            'created': 'true',
          },
        );
      case 'budget.update':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget.update:$query',
          data: {'budgetId': query, 'updated': 'true'},
        );
      case 'budget.approve':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget.approve:$query',
          data: {'budgetId': query, 'status': 'Approved'},
        );
      case 'budget.reject':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget.reject:$query',
          data: {'budgetId': query, 'status': 'Rejected'},
        );
      case 'budget.items':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget.items:$query',
          data: {'budgetId': query, 'items': '3'},
        );
      case 'budget.totals':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget.totals:$query',
          data: {'budgetId': query, 'total': '8000', 'currency': 'BRL'},
        );
      case 'budget.history':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:budget.history:$query',
          data: {'budgetId': query, 'items': '3'},
        );
      case 'equipment.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment:$query',
          data: {
            'equipmentId': 'eq-mock-1',
            'name': query,
            'tool': tool.id.value,
          },
          references: const [
            AssistantToolReference(
              key: 'equipment',
              value: 'eq-mock-1',
              kind: 'equipment',
            ),
          ],
        );
      case 'equipment.reserve':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.reserve:$query',
          data: {'equipmentId': query, 'status': 'Reservado'},
        );
      case 'equipment.release':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.release:$query',
          data: {'equipmentId': query, 'status': 'Disponível'},
        );
      case 'equipment.availability':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.availability:$query',
          data: {'equipmentId': query, 'available': 'true'},
        );
      case 'equipment.reservations':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.reservations:$query',
          data: {'equipmentId': query, 'reservations': '1'},
        );
      case 'equipment.maintenance':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.maintenance:$query',
          data: {'equipmentId': query, 'inMaintenance': 'false'},
        );
      case 'equipment.history':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.history:$query',
          data: {'equipmentId': query, 'items': '2'},
        );
      case 'equipment.location':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.location:$query',
          data: {'equipmentId': query, 'location': 'Depósito A'},
        );
      case 'equipment.kit':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:equipment.kit:$query',
          data: {'kitId': 'kit-mock', 'items': '3'},
        );
      case 'schedule.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule:$query',
          data: {
            'scheduleId': 'sch-mock-1',
            'title': query,
            'tool': tool.id.value,
          },
          references: const [
            AssistantToolReference(
              key: 'schedule',
              value: 'sch-mock-1',
              kind: 'schedule',
            ),
          ],
        );
      case 'schedule.create':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.create:$query',
          data: {
            'scheduleId': 'sch-new-mock',
            'title': query,
            'created': 'true',
          },
        );
      case 'schedule.update':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.update:$query',
          data: {'scheduleId': query, 'updated': 'true'},
        );
      case 'schedule.cancel':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.cancel:$query',
          data: {'scheduleId': query, 'status': 'Cancelado'},
        );
      case 'schedule.daily':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.daily:$query',
          data: {'items': '2', 'label': 'daily'},
        );
      case 'schedule.weekly':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.weekly:$query',
          data: {'items': '5', 'label': 'weekly'},
        );
      case 'schedule.team':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.team:$query',
          data: {'members': '2'},
        );
      case 'schedule.resources':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.resources:$query',
          data: {'resources': '2'},
        );
      case 'schedule.conflicts':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:schedule.conflicts:$query',
          data: {'conflicts': '1'},
        );
      case 'financial.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial:$query',
          data: {
            'transactionId': 'fin-mock-1',
            'title': query,
            'tool': tool.id.value,
          },
          references: const [
            AssistantToolReference(
              key: 'transaction',
              value: 'fin-mock-1',
              kind: 'financial',
            ),
          ],
        );
      case 'financial.receivable':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.receivable:$query',
          data: {'total': '18100', 'items': '2'},
        );
      case 'financial.payable':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.payable:$query',
          data: {'total': '6450', 'items': '3'},
        );
      case 'financial.cashflow':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.cashflow:$query',
          data: {'balance': '11650', 'label': 'semana'},
        );
      case 'financial.summary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.summary:$query',
          data: {'receivable': '18100', 'payable': '6450'},
        );
      case 'financial.indicators':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.indicators:$query',
          data: {'indicators': '2'},
        );
      case 'financial.overdue':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.overdue:$query',
          data: {'overdue': '1'},
        );
      case 'financial.payment':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.payment:$query',
          data: {'transactionId': 'fin-pay-mock', 'status': 'Pago'},
        );
      case 'financial.receipt':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:financial.receipt:$query',
          data: {'transactionId': 'fin-rec-mock', 'status': 'Recebido'},
        );
      case 'logistics.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics:$query',
          data: {
            'deliveryId': 'del-mock-1',
            'title': query,
            'tool': tool.id.value,
          },
          references: const [
            AssistantToolReference(
              key: 'delivery',
              value: 'del-mock-1',
              kind: 'logistics',
            ),
          ],
        );
      case 'logistics.schedule':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.schedule:$query',
          data: {'deliveries': '3'},
        );
      case 'logistics.vehicles':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.vehicles:$query',
          data: {'vehicles': '2', 'first': 'Caminhão 01'},
        );
      case 'logistics.drivers':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.drivers:$query',
          data: {'drivers': '2', 'first': 'Equipe Montagem A'},
        );
      case 'logistics.routes':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.routes:$query',
          data: {'routes': '1', 'label': 'Rota Centro → Hotel'},
        );
      case 'logistics.loading':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.loading:$query',
          data: {'items': '3', 'label': 'Checklist de carregamento'},
        );
      case 'logistics.unloading':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.unloading:$query',
          data: {'items': '2', 'label': 'Checklist de descarregamento'},
        );
      case 'logistics.status':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.status:$query',
          data: {'status': 'Em trânsito'},
        );
      case 'logistics.updateStatus':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:logistics.updateStatus:$query',
          data: {'deliveryId': 'del-mock-1', 'status': 'Concluído'},
        );
      case 'analytics.dashboard':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.dashboard:$query',
          data: {
            'eventsThisMonth': '42',
            'revenue': '318000',
            'conversionRate': '0.68',
          },
        );
      case 'analytics.overview':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.overview:$query',
          data: {'modules': '8', 'highlights': '6'},
        );
      case 'analytics.financial':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.financial:$query',
          data: {'kpis': '2', 'revenue': '318000'},
        );
      case 'analytics.sales':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.sales:$query',
          data: {'kpis': '2', 'conversion': '68'},
        );
      case 'analytics.operations':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.operations:$query',
          data: {'kpis': '2', 'events': '42'},
        );
      case 'analytics.equipment':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.equipment:$query',
          data: {'kpis': '2', 'maintenance': '4'},
        );
      case 'analytics.team':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.team:$query',
          data: {'kpis': '2', 'top': 'Equipe Montagem A'},
        );
      case 'analytics.alerts':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.alerts:$query',
          data: {'alerts': '2'},
        );
      case 'analytics.insights':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:analytics.insights:$query',
          data: {'insights': '2'},
        );
      case 'cross.business':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:cross.business:$query',
          data: {'score': '0.78', 'label': 'Saúde operacional boa'},
        );
      case 'cross.events':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:cross.events:$query',
          data: {
            'event': 'Evento João',
            'chain': 'Contrato assinado → Pagamento pendente',
          },
        );
      case 'cross.customers':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:cross.customers:$query',
          data: {'customer': 'João', 'pendingPayments': '1'},
        );
      case 'cross.contracts':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:cross.contracts:$query',
          data: {'risk': 'alto', 'contract': 'Contrato Evento João'},
        );
      case 'cross.equipment':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:cross.equipment:$query',
          data: {'items': '2', 'summary': 'Equipamentos reservados'},
        );
      case 'cross.schedule':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:cross.schedule:$query',
          data: {'conflicts': '1'},
        );
      case 'cross.search':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:cross.search:$query',
          data: {'insights': '1', 'modules': '6'},
        );
      case 'workflow.create':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.create:$query',
          data: {'workflowId': 'wf-create', 'steps': '8', 'completed': '8'},
        );
      case 'workflow.prepare':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.prepare:$query',
          data: {'workflowId': 'wf-prepare', 'steps': '6', 'completed': '6'},
        );
      case 'workflow.close':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.close:$query',
          data: {'workflowId': 'wf-close', 'steps': '4', 'completed': '4'},
        );
      case 'workflow.proposal':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.proposal:$query',
          data: {'workflowId': 'wf-proposal', 'steps': '3'},
        );
      case 'workflow.contract':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.contract:$query',
          data: {'workflowId': 'wf-contract', 'steps': '3'},
        );
      case 'workflow.financial':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.financial:$query',
          data: {'workflowId': 'wf-financial', 'steps': '3'},
        );
      case 'workflow.checklist':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.checklist:$query',
          data: {'missing': '0', 'items': '8'},
        );
      case 'workflow.readiness':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow.readiness:$query',
          data: {'ready': 'true', 'completedSteps': '8'},
        );
      case 'safe.plan':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.plan:$query',
          data: {'planId': 'plan-mock', 'steps': '3', 'risk': 'medium'},
        );
      case 'safe.validate':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.validate:$query',
          data: {'valid': 'true'},
        );
      case 'safe.dryrun':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.dryrun:$query',
          data: {'impact': 'none', 'persisted': 'false'},
        );
      case 'safe.confirm':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.confirm:$query',
          data: {'token': 'tok-mock', 'required': 'true'},
        );
      case 'safe.execute':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.execute:$query',
          data: {'status': 'success', 'persisted': 'false'},
        );
      case 'safe.cancel':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.cancel:$query',
          data: {'status': 'cancelled'},
        );
      case 'safe.retry':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.retry:$query',
          data: {'status': 'retried', 'attempt': '2'},
        );
      case 'safe.compensate':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:safe.compensate:$query',
          data: {'status': 'compensated'},
        );
      case 'findSupplier':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:supplier:$query',
          data: {'supplierId': 'sup-mock-1'},
          references: const [
            AssistantToolReference(
              key: 'supplier',
              value: 'sup-mock-1',
              kind: 'supplier',
            ),
          ],
        );
      case 'createReminder':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:reminder:planned:$query',
          data: {'reminderId': 'rem-mock-1', 'planned': 'true'},
          confidence: 0.9,
        );
      case 'openWorkflow':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:workflow:open:$query',
          data: {'workflowId': query.isEmpty ? 'wf-mock-1' : query},
          confidence: 0.9,
        );
      case 'assistant.voiceStatus':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.voiceStatus',
          data: {'status': 'notSupported', 'canSpeak': 'false'},
        );
      case 'assistant.session':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.session',
          data: {
            'status': 'ephemeral',
            'canConversationMemory': 'false',
            'persistent': 'false',
          },
        );
      case 'assistant.context':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.context',
          data: {'status': 'ephemeral', 'canConversationMemory': 'false'},
        );
      case 'assistant.memory':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.memory',
          data: {
            'status': 'ephemeral',
            'scope': 'session',
            'persistent': 'false',
            'storesPersonalData': 'false',
          },
        );
      case 'assistant.history':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.history',
          data: {'status': 'ephemeral', 'turns': '0'},
        );
      case 'assistant.references':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.references',
          data: {'status': 'ephemeral', 'resolved': '0'},
        );
      case 'assistant.dailyBrief':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.dailyBrief',
          data: {
            'status': 'readOnly',
            'canDailyBrief': 'false',
            'autoExecute': 'false',
          },
        );
      case 'assistant.executiveSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.executiveSummary',
          data: {'status': 'readOnly', 'title': 'Briefing executivo do dia'},
        );
      case 'assistant.briefRecommendations':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.briefRecommendations',
          data: {'status': 'readOnly', 'executable': 'false', 'count': '0'},
        );
      case 'assistant.today':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.today',
          data: {'status': 'readOnly', 'scope': 'today'},
        );
      case 'assistant.operationsToday':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.operationsToday',
          data: {'status': 'readOnly', 'scope': 'operations'},
        );
      case 'assistant.monitor':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.monitor',
          data: {
            'status': 'readOnly',
            'canBusinessMonitoring': 'false',
            'autoExecute': 'false',
          },
        );
      case 'assistant.alerts':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.alerts',
          data: {'status': 'readOnly', 'count': '0', 'autoExecute': 'false'},
        );
      case 'assistant.monitorStatus':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.monitorStatus',
          data: {
            'enabled': 'false',
            'mutatesData': 'false',
            'externalNotifications': 'false',
          },
        );
      case 'assistant.monitorRules':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.monitorRules',
          data: {'status': 'readOnly', 'rules': '6'},
        );
      case 'assistant.todayAlerts':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.todayAlerts',
          data: {
            'status': 'readOnly',
            'scope': 'today',
            'autoExecute': 'false',
          },
        );
      case 'assistant.explain':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.explain',
          data: {
            'status': 'evidenceBased',
            'canExplainBusinessReasoning': 'false',
            'inventsEvidence': 'false',
          },
        );
      case 'assistant.why':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.why',
          data: {'status': 'evidenceBased', 'inventsEvidence': 'false'},
        );
      case 'assistant.evidence':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.evidence',
          data: {'status': 'evidenceBased', 'invented': 'false', 'count': '0'},
        );
      case 'assistant.reasoning':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.reasoning',
          data: {'status': 'evidenceBased', 'reasonCount': '0'},
        );
      case 'assistant.confidence':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.confidence',
          data: {
            'status': 'evidenceBased',
            'levels': 'LOW,MEDIUM,HIGH,VERY_HIGH',
          },
        );
      case 'assistant.patterns':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.patterns',
          data: {
            'status': 'historical',
            'canDetectBusinessPatterns': 'false',
            'forecast': 'false',
          },
        );
      case 'assistant.patternHistory':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.patternHistory',
          data: {
            'status': 'historical',
            'forecast': 'false',
            'distinctFrom': 'assistant.history',
          },
        );
      case 'assistant.recurrence':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.recurrence',
          data: {'status': 'historical', 'prediction': 'false'},
        );
      case 'assistant.patternSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.patternSummary',
          data: {'status': 'historical', 'forecast': 'false'},
        );
      case 'assistant.patternsToday':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.patternsToday',
          data: {'status': 'historical', 'scope': 'today', 'forecast': 'false'},
        );
      case 'assistant.draft':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.draft',
          data: {
            'status': 'draft',
            'canCreateDraftActions': 'false',
            'executes': 'false',
            'confirmationRequired': 'true',
          },
        );
      case 'assistant.preview':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.preview',
          data: {
            'status': 'preview',
            'shows': 'newFields,changedFields,missingRequired,validations',
            'executes': 'false',
          },
        );
      case 'assistant.validateDraft':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.validateDraft',
          data: {
            'status': 'validated',
            'severities': 'OK,WARNING,ERROR',
            'executes': 'false',
          },
        );
      case 'assistant.confirmation':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.confirmation',
          data: {
            'status': 'awaitingConfirmation',
            'next': 'SafeAction.requestConfirmation',
            'executes': 'false',
          },
        );
      case 'assistant.pendingDrafts':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.pendingDrafts',
          data: {'status': 'list', 'persists': 'false', 'executes': 'false'},
        );
      case 'assistant.plan':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.plan',
          data: {
            'status': 'planned',
            'canExecutionPlanning': 'false',
            'executes': 'false',
            'requiresConfirmation': 'true',
          },
        );
      case 'assistant.goal':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.goal',
          data: {'status': 'interpreted', 'executes': 'false'},
        );
      case 'assistant.planSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.planSummary',
          data: {'status': 'summary', 'executes': 'false'},
        );
      case 'assistant.nextStep':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.nextStep',
          data: {'status': 'next', 'executes': 'false'},
        );
      case 'assistant.executionPlan':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.executionPlan',
          data: {
            'status': 'fullPlan',
            'next': 'Draft → Preview → Validation → Confirmation → Safe Action',
            'executes': 'false',
          },
        );
      case 'assistant.workingContext':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.workingContext',
          data: {
            'status': 'ephemeral',
            'canConversationContext': 'false',
            'persists': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.context',
          },
        );
      case 'assistant.resume':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.resume',
          data: {'status': 'resume', 'persists': 'false', 'executes': 'false'},
        );
      case 'assistant.contextSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.contextSummary',
          data: {
            'status': 'summary',
            'persists': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.summary',
          },
        );
      case 'assistant.pending':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.pending',
          data: {
            'status': 'pending',
            'persists': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.pendingDrafts',
          },
        );
      case 'assistant.clearContext':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.clearContext',
          data: {'status': 'cleared', 'persists': 'false', 'executes': 'false'},
        );
      case 'assistant.explainPlan':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.explainPlan',
          data: {
            'status': 'explained',
            'canExplainPlans': 'false',
            'invented': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.explain',
          },
        );
      case 'assistant.whyPlan':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.whyPlan',
          data: {
            'status': 'why',
            'invented': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.why',
          },
        );
      case 'assistant.planEvidence':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.planEvidence',
          data: {
            'status': 'evidence',
            'invented': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.evidence',
          },
        );
      case 'assistant.planConfidence':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.planConfidence',
          data: {
            'status': 'confidence',
            'levels': 'LOW,MEDIUM,HIGH,VERY_HIGH',
            'invented': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.confidence',
          },
        );
      case 'assistant.planReasoning':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.planReasoning',
          data: {
            'status': 'reasoning',
            'invented': 'false',
            'executes': 'false',
            'distinctFrom': 'assistant.reasoning',
          },
        );
      case 'assistant.safeAction':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.safeAction',
          data: {
            'status': 'orchestrated',
            'canSafeActionOrchestration': 'false',
            'executes': 'false',
            'executor': 'FUTURO',
            'distinctFrom': 'safe.plan',
          },
        );
      case 'assistant.reviewAction':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.reviewAction',
          data: {'status': 'review', 'executes': 'false'},
        );
      case 'assistant.approveAction':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.approveAction',
          data: {
            'status': 'READY_FOR_EXECUTION',
            'executes': 'false',
            'executor': 'FUTURO',
          },
        );
      case 'assistant.rejectAction':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.rejectAction',
          data: {'status': 'REJECTED', 'executes': 'false'},
        );
      case 'assistant.pendingActions':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.pendingActions',
          data: {'status': 'pending', 'persists': 'false', 'executes': 'false'},
        );
      case 'assistant.workflow':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.workflow',
          data: {
            'status': 'coordinated',
            'canOperationalWorkflow': 'false',
            'executes': 'false',
            'coordinatesOnly': 'true',
            'distinctFrom': 'workflow.create',
          },
        );
      case 'assistant.workflowSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.workflowSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields': 'objective,currentStep,pending,blockers,nextStep',
          },
        );
      case 'assistant.workflowStatus':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.workflowStatus',
          data: {
            'status': 'IN_PROGRESS',
            'states':
                'CREATED,IN_PROGRESS,WAITING_CONFIRMATION,BLOCKED,COMPLETED,CANCELLED',
            'executes': 'false',
          },
        );
      case 'assistant.nextWorkflowStep':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.nextWorkflowStep',
          data: {
            'status': 'next',
            'executes': 'false',
            'distinctFrom': 'assistant.nextStep',
          },
        );
      case 'assistant.cancelWorkflow':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.cancelWorkflow',
          data: {
            'status': 'CANCELLED',
            'executes': 'false',
            'persists': 'false',
          },
        );
      case 'assistant.timeline':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.timeline',
          data: {
            'status': 'appendOnly',
            'canOperationalTimeline': 'false',
            'executes': 'false',
            'persists': 'false',
            'replacesAudit': 'false',
            'distinctFrom': 'event.timeline',
          },
        );
      case 'assistant.timelineSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.timelineSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields':
                'lastActivity,stepCount,pending,lastDecision,lastConfirmation',
          },
        );
      case 'assistant.lastActivity':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.lastActivity',
          data: {'status': 'last', 'executes': 'false', 'persists': 'false'},
        );
      case 'assistant.workflowHistory':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.workflowHistory',
          data: {
            'status': 'history',
            'executes': 'false',
            'groupedBy': 'correlationId',
            'distinctFrom': 'assistant.history',
          },
        );
      case 'assistant.timelineEvents':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.timelineEvents',
          data: {
            'status': 'events',
            'executes': 'false',
            'types':
                'CONVERSATION,WORKFLOW,GOAL,PLAN,DECISION,DRAFT,SAFE_ACTION,SYSTEM',
          },
        );
      case 'assistant.operationalSession':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.operationalSession',
          data: {
            'status': 'active',
            'canOperationalSessions': 'false',
            'executes': 'false',
            'persists': 'false',
            'replacesWorkflow': 'false',
            'distinctFrom': 'assistant.session',
          },
        );
      case 'assistant.sessionSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.sessionSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields':
                'duration,workflow,lastActivity,pending,nextStep,eventCount',
          },
        );
      case 'assistant.sessionStatus':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.sessionStatus',
          data: {
            'status': 'ACTIVE',
            'states':
                'CREATED,ACTIVE,WAITING_CONFIRMATION,PAUSED,COMPLETED,CANCELLED,EXPIRED',
            'executes': 'false',
            'distinctFrom': 'assistant.session',
          },
        );
      case 'assistant.resumeSession':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.resumeSession',
          data: {
            'status': 'resumed',
            'executes': 'false',
            'distinctFrom': 'assistant.resume',
          },
        );
      case 'assistant.closeSession':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.closeSession',
          data: {
            'status': 'COMPLETED',
            'executes': 'false',
            'persists': 'false',
          },
        );
      case 'assistant.operationalMemory':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.operationalMemory',
          data: {
            'status': 'consolidated',
            'canOperationalMemory': 'false',
            'executes': 'false',
            'persists': 'false',
            'replacesTimeline': 'false',
            'replacesContext': 'false',
            'distinctFrom': 'assistant.memory',
          },
        );
      case 'assistant.memorySummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.memorySummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields': 'active,highPriority,expired,workflowRelated,lastUpdated',
          },
        );
      case 'assistant.findMemory':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.findMemory',
          data: {'status': 'found', 'executes': 'false', 'persists': 'false'},
        );
      case 'assistant.clearMemory':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.clearMemory',
          data: {'status': 'cleared', 'executes': 'false', 'persists': 'false'},
        );
      case 'assistant.memoryStatus':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.memoryStatus',
          data: {
            'status': 'ready',
            'priorities': 'LOW,NORMAL,HIGH,CRITICAL',
            'executes': 'false',
            'distinctFrom': 'assistant.memory',
          },
        );
      case 'assistant.operationalRecommendations':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.operationalRecommendations',
          data: {
            'status': 'suggested',
            'canOperationalRecommendations': 'false',
            'executes': 'false',
            'altersWorkflow': 'false',
            'createsDraft': 'false',
            'distinctFrom': 'assistant.recommendations',
          },
        );
      case 'assistant.recommendationSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.recommendationSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields': 'total,critical,pending,accepted,dismissed,last',
          },
        );
      case 'assistant.acceptRecommendation':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.acceptRecommendation',
          data: {
            'status': 'accepted',
            'executes': 'false',
            'createsDraft': 'false',
          },
        );
      case 'assistant.dismissRecommendation':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.dismissRecommendation',
          data: {'status': 'dismissed', 'executes': 'false'},
        );
      case 'assistant.findRecommendation':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.findRecommendation',
          data: {'status': 'found', 'executes': 'false', 'persists': 'false'},
        );
      case 'assistant.operationalInsights':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.operationalInsights',
          data: {
            'status': 'diagnosed',
            'canOperationalInsights': 'false',
            'executes': 'false',
            'recommends': 'false',
            'altersWorkflow': 'false',
            'altersTimeline': 'false',
            'altersMemory': 'false',
            'distinctFrom': 'assistant.insights',
          },
        );
      case 'assistant.insightSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.insightSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields': 'active,warnings,critical,dismissed,lastUpdated',
          },
        );
      case 'assistant.findInsight':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.findInsight',
          data: {'status': 'found', 'executes': 'false', 'persists': 'false'},
        );
      case 'assistant.dismissInsight':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.dismissInsight',
          data: {'status': 'dismissed', 'executes': 'false'},
        );
      case 'assistant.refreshInsights':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.refreshInsights',
          data: {
            'status': 'refreshed',
            'executes': 'false',
            'persists': 'false',
            'recommends': 'false',
          },
        );
      case 'assistant.operationalIntelligence':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.operationalIntelligence',
          data: {
            'status': 'orchestrated',
            'canOperationalIntelligence': 'false',
            'executes': 'false',
            'altersWorkflow': 'false',
            'altersTimeline': 'false',
            'altersMemory': 'false',
            'createsDraft': 'false',
            'firesSafeAction': 'false',
          },
        );
      case 'assistant.intelligenceSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.intelligenceSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields':
                'status,workflow,session,criticalMemories,criticalRecommendations,criticalInsights,pending,nextStep',
          },
        );
      case 'assistant.refreshOperationalState':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.refreshOperationalState',
          data: {
            'status': 'refreshed',
            'executes': 'false',
            'persists': 'false',
            'createsDraft': 'false',
          },
        );
      case 'assistant.operationalStatus':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.operationalStatus',
          data: {
            'status': 'HEALTHY',
            'executes': 'false',
            'firesSafeAction': 'false',
          },
        );
      case 'assistant.findOperationalState':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.findOperationalState',
          data: {'status': 'found', 'executes': 'false', 'persists': 'false'},
        );
      case 'assistant.commercialContext':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.commercialContext',
          data: {
            'status': 'analyzed',
            'canCommercialCopilot': 'false',
            'executes': 'false',
            'createsDraft': 'false',
            'createsQuote': 'false',
            'createsContract': 'false',
            'altersErp': 'false',
          },
        );
      case 'assistant.commercialSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.commercialSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'fields':
                'overallSituation,client,event,pending,risks,opportunities,nextAction,nextContact,opportunityLevel',
          },
        );
      case 'assistant.commercialSignals':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.commercialSignals',
          data: {'status': 'detected', 'executes': 'false'},
        );
      case 'assistant.commercialRisks':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.commercialRisks',
          data: {
            'status': 'detected',
            'executes': 'false',
            'createsDraft': 'false',
          },
        );
      case 'assistant.commercialOpportunities':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.commercialOpportunities',
          data: {
            'status': 'detected',
            'executes': 'false',
            'createsQuote': 'false',
            'createsContract': 'false',
          },
        );
      case 'assistant.multimodalAnalysis':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.multimodalAnalysis',
          data: {
            'status': 'analyzed',
            'canMultimodalIntelligence': 'false',
            'executes': 'false',
            'interpretsRealMedia': 'false',
            'writesContext': 'false',
            'writesMemory': 'false',
            'distinctFrom': 'assistant.media',
          },
        );
      case 'assistant.multimodalSummary':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.multimodalSummary',
          data: {
            'status': 'summary',
            'executes': 'false',
            'feedsBudgetAutomatically': 'false',
          },
        );
      case 'assistant.multimodalObservations':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.multimodalObservations',
          data: {'status': 'listed', 'executes': 'false', 'biometric': 'false'},
        );
      case 'assistant.multimodalRequirements':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.multimodalRequirements',
          data: {
            'status': 'listed',
            'executes': 'false',
            'autoConfirmed': 'false',
            'createsQuote': 'false',
          },
        );
      case 'assistant.multimodalRisks':
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.succeeded,
          message: 'mock:assistant.multimodalRisks',
          data: {
            'status': 'listed',
            'executes': 'false',
            'firesSafeAction': 'false',
          },
        );

      default:
        if (id == 'assistant.followup') {
          return AssistantToolResult(
            toolId: tool.id,
            status: AssistantToolExecutionStatus.succeeded,
            message: 'mock:assistant.followup',
            data: {
              'prompt': 'Próximos passos sugeridos: revisar contratos',
              'executes': 'false',
            },
          );
        }
        if (id == 'data.capabilities') {
          return AssistantToolResult(
            toolId: tool.id,
            status: AssistantToolExecutionStatus.succeeded,
            message: 'mock:data.capabilities',
            data: {'customer': 'false', 'event': 'false', 'readOnly': 'true'},
          );
        }
        if (id.startsWith('data.') ||
            id.startsWith('assistant.media') ||
            id.startsWith('assistant.image') ||
            id.startsWith('assistant.audio') ||
            id.startsWith('assistant.document') ||
            id.startsWith('assistant.video') ||
            id.startsWith('assistant.voice') ||
            id == 'assistant.speak' ||
            id == 'assistant.stopVoice' ||
            id == 'assistant.voiceSettings' ||
            id == 'assistant.health' ||
            id == 'assistant.metrics' ||
            id == 'assistant.cache' ||
            id == 'assistant.performance' ||
            id == 'assistant.resilience' ||
            id == 'assistant.summary' ||
            id == 'assistant.insights' ||
            id == 'assistant.priority' ||
            id == 'assistant.recommendations') {
          return AssistantToolResult(
            toolId: tool.id,
            status: AssistantToolExecutionStatus.succeeded,
            message: 'mock:$id',
            data: {'status': 'notSupported', 'executes': 'false', 'tool': id},
          );
        }
        return AssistantToolResult(
          toolId: tool.id,
          status: AssistantToolExecutionStatus.failed,
          error: AssistantToolError(
            code: AssistantToolErrorCode.unknownTool,
            message: 'No mock handler for $id',
          ),
          confidence: 0,
        );
    }
  }

  void _observe(
    AssistantToolRequest request,
    AssistantToolResult result,
    DateTime started,
  ) {
    final finished = _clock().toUtc();
    _observer.record(
      AssistantToolExecution(
        toolId: request.toolId,
        status: result.status,
        timestamp: finished,
        correlationId: request.context.correlationId,
        latencyMs: finished.difference(started).inMilliseconds,
        errorCode: result.error?.code.name,
        permission: describe(request.toolId)?.policy.permissions.first,
        confidence: result.confidence,
      ),
    );
  }
}
