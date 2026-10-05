/// FASE 2.5 — the brain no longer belongs to PLAY.
///
/// Before the consolidation this file held [AgentCorePlayBridge], which made the
/// Agent Core look like a PLAY-owned component. The brain is now reached through
/// [AgentCoreGateway] / [AgentCoreConversation], which any surface (PLAY today,
/// WhatsApp later) opens without re-implementing intelligence.
///
/// The alias below is kept only so surfaces wired before the consolidation keep
/// compiling. New code imports `agent_core_gateway.dart` directly.
library;

import 'agent_core_gateway.dart';

export 'agent_core_gateway.dart';

typedef AgentCorePlayBridge = AgentCoreConversation;
