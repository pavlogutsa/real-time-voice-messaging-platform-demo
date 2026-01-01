# Implementation Stages – AI-Ready Real-Time Voice & Messaging Platform (Local-First MVP)

This document defines **incremental, executable implementation stages** for building a Bandwidth-like AI-ready communications platform.  
Each stage results in a **working system**, with clear acceptance criteria and planned stubs that will be replaced later.

---

## Stage 0 – Platform Skeleton & Local Infrastructure

### Goal
Create a runnable local foundation: Kafka, Redis, shared contracts, and a minimal Spring Boot service that can publish/consume events.

### Deliverables
- Monorepo structure (Gradle or Maven)
- `docker-compose.yml` with:
  - Kafka (KRaft mode preferred)
  - Redis
  - Kafka UI (optional but recommended)
- `platform-contracts` module:
  - Event envelope
  - Topic name constants
  - Core identifiers (`tenantId`, `sessionId`, `eventId`)
- One minimal Spring Boot service that:
  - Publishes a test event
  - Consumes it back

### Stubs
- No domain logic yet
- No voice/messaging concepts yet

### Acceptance Criteria
- `docker compose up` brings up Kafka + Redis
- Service successfully produces and consumes a Kafka event
- Events visible in Kafka UI

---

## Stage 1 – Call Lifecycle & Session Ownership

### Goal
Introduce the concept of a **call session** and session-scoped state.

### Deliverables
- `edge-gateway-svc`
  - `POST /calls` → creates `callId`
  - Emits `CallStarted` event
- `session-router-svc`
  - Assigns session ownership (simple consistent hash or round-robin)
  - Adds `assignedInstanceId` metadata
- `orchestrator-svc`
  - Consumes `CallStarted`
  - Creates session record in Redis
  - Initial state: `LISTENING`

### Stubs
- No audio
- No STT/TTS
- No AI logic

### Acceptance Criteria
- Starting a call produces `CallStarted`
- Orchestrator creates and tracks session state
- Session data visible in Redis

---

## Stage 2 – Mock STT Pipeline (Text-Based Turns)

### Goal
Introduce **turn-based conversation** using mocked STT.

### Deliverables
- `stt-svc` (mock)
  - Consumes inbound “audio frames” (actually text chunks)
  - Emits:
    - `TranscriptPartial`
    - `TranscriptFinal`
- `edge-gateway-svc`
  - `POST /calls/{callId}/utterance`
  - Sends scripted utterance events
- `orchestrator-svc`
  - On `TranscriptFinal`:
    - Detects turn end
    - Generates response via simple rules engine
    - Emits `AgentResponseText`

### Stubs
- No real audio
- No TTS
- No LLM
- No tools

### Acceptance Criteria
- User sends utterance
- Transcript events appear in Kafka
- Orchestrator produces agent text response

---

## Stage 3 – Mock TTS & Full Duplex Simulation

### Goal
Complete the **bidirectional loop**: user speaks → agent responds → “audio” is played.

### Deliverables
- `tts-svc` (mock)
  - Consumes `AgentResponseText`
  - Emits outbound “audio frames” (text-as-audio)
- `edge-gateway-svc`
  - Subscribes to outbound frames
  - “Plays” them (logs + stores per session)
- `orchestrator-svc`
  - Adds `SPEAKING` state during TTS playback

### Stubs
- Audio frames are not real audio
- No barge-in yet

### Acceptance Criteria
- Full loop works:
  - Utterance → transcript → agent response → outbound frames
- Orchestrator transitions through LISTENING → SPEAKING → LISTENING

---

## Stage 4 – Barge-In, Turn Control & Backpressure Basics

### Goal
Demonstrate **real-time conversational control**.

### Deliverables
- `orchestrator-svc`
  - Detects barge-in:
    - If `SPEAKING` and new `TranscriptPartial` arrives
  - Emits `StopTTS`
  - Transitions back to `LISTENING`
- `tts-svc`
  - Stops frame emission on `StopTTS`
- Basic backpressure handling:
  - Bounded internal queues
  - Drop counters for non-critical events
- Metrics events emitted to `platform.metrics.v1`

### Stubs
- Silence detection simplified (manual timing or immediate partial)
- No advanced VAD

### Acceptance Criteria
- User interrupts agent speech
- TTS stops immediately
- Agent listens again
- Metrics reflect dropped/processed events

---

## Stage 5 – Tool Gateway & Enterprise Data Access

### Goal
Introduce **grounded answers** via controlled tool calls.

### Deliverables
- `tool-gateway-svc`
  - H2 in-memory DB
  - Tenant-scoped mock data:
    - Customers
    - Orders
    - Tickets
  - Audit logging for all tool calls
- `orchestrator-svc`
  - Simple intent detection (rules/regex)
  - Tool call execution (HTTP sync initially)
  - Tool result incorporated into agent response

### Stubs
- No LLM
- No RAG

### Acceptance Criteria
- “What is my order status 123?”
- Tool is called
- Correct data returned
- Audit event emitted

---

## Stage 6 – LLM Integration (Pluggable)

### Goal
Replace rule-based agent with **LLM-driven reasoning**, while keeping orchestration control.

### Deliverables
- `llm-adapter` (inside orchestrator or separate svc)
  - Mock LLM first (deterministic responses)
  - Interface supports:
    - Tool call requests
    - Final response generation
- `orchestrator-svc`
  - Tool-calling loop:
    - LLM → tool → LLM → response
  - Timeouts + token budget placeholders
  - Degradation path if LLM slow/unavailable

### Stubs
- Real provider integration deferred
- No RAG yet

### Acceptance Criteria
- LLM-style responses generated
- Tool calling still works
- System degrades gracefully on LLM timeout

---

## Stage 7 – RAG Service (Knowledge Grounding)

### Goal
Add **enterprise knowledge grounding**.

### Deliverables
- `rag-svc`
  - Document ingestion from local folder
  - Embedding generation
  - Vector search (pgvector or OpenSearch local)
- `orchestrator-svc`
  - Intent-based RAG gating
  - Injects retrieved snippets into LLM prompt
- Responses include citations/source IDs

### Stubs
- Small doc set
- Simple reranking or none

### Acceptance Criteria
- Policy/FAQ questions produce grounded answers
- Source IDs included in responses

---

## Stage 8 – Scale, Resilience & Degradation Demo

### Goal
Prove **platform-grade behavior under stress**.

### Deliverables
- Load generator (simulate many concurrent calls)
- Metrics dashboard:
  - p50 / p95 latency
  - Queue depth
  - Drop counters
- Demonstrated mitigations:
  - Circuit breakers (LLM / tools)
  - Load shedding (reject new AI calls)
  - Priority lanes (conversation > analytics)
- Chaos toggles:
  - Inject latency
  - Kill a service
  - Slow Kafka consumer

### Acceptance Criteria
- System degrades, not collapses
- Calls complete even when AI disabled
- Metrics clearly show mitigation behavior

---

## Local MVP Definition

**End of Stage 4** qualifies as a complete local MVP:
- Session-based calls
- Streaming transcript events
- Agent responses with TTS playback
- Barge-in support
- Observable metrics
- Fully runnable via Docker Compose

Stages 5–8 demonstrate **enterprise AI readiness**, not just functionality.

---

## Next Step
Proceed to **Stage 0 implementation artifacts**:
- Repo layout
- `docker-compose.yml`
- `platform-contracts` module
- Minimal Spring Boot Kafka producer/consumer
