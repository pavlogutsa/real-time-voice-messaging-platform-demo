# AI-Ready Real-Time Voice + Messaging Demo Platform

## Goals (what this demo must prove)
- Real-time, event-driven communications core (voice + messaging)
- Streaming pipeline (audio frames + transcript events + agent events)
- Session ownership (session affinity by callId/conversationId)
- Orchestration with state machine + barge-in + tool calls + optional RAG
- Backpressure + load shedding + circuit breakers + degradation modes
- Multi-tenant isolation (basic tenantId propagation)
- Fully runnable locally (Docker Compose) and later deployable to AWS (EKS/MSK/etc.)
- Minimal MVP but end-to-end functional (calls/messages flow through, agent responds)

## Non-goals (keep MVP minimal)
- Building a real SIP/PSTN network (we’ll simulate locally)
- Perfect speech quality / human-grade AI (we’ll use mock STT/TTS first, then optional real providers)
- Full contact-center UI (we’ll provide simple web UI + APIs)

---

# Architecture Overview

## High-level components
1) **Edge Gateway** (local simulator first)
- Accepts a "call" or "message" session
- For voice: streams fake or prerecorded audio frames into the system
- Receives outbound TTS frames and plays/records them (simulated)
- Emits events: CallStarted, CallEnded, etc.

2) **Session Router**
- Auth (stub local), tenant routing
- Assigns a session to an orchestrator instance (session affinity)
- Publishes stream references/events into Kafka

3) **Orchestrator (Turn Manager)**
- Owns the call state machine per session
- Consumes transcript events, decides when a user turn ends
- Calls tools + (later) RAG + (later) LLM
- Produces agent responses (text) + TTS requests
- Handles barge-in (stop speaking when user resumes)

4) **Streaming STT (mock -> real)**
- Consumes audio frames
- Emits TranscriptPartial + TranscriptFinal

5) **Streaming TTS (mock -> real)**
- Consumes agent text
- Emits audio frames to be “played” by gateway

6) **Tool Gateway (mock -> real)**
- Customer/account/order lookup, ticket create, etc.
- Enforces tenant isolation + redaction + audit log

7) **RAG Service (optional stage)**
- Vector search + rerank
- Returns grounded snippets with citations

8) **Observability + Control**
- Metrics/events topic
- Health endpoints, readiness/liveness, tracing later

---

# Event Backbone (Kafka-first)

## Topics (local Kafka)
All events are JSON initially (easy to iterate). Later optional Avro/Schema Registry.
- `call.lifecycle.v1`  
  - CallStarted, CallEnded, TransferRequested, BargeInDetected
- `media.frames.in.v1`  
  - inbound audio frames (simulated frames as bytes/base64)
- `media.frames.out.v1`  
  - outbound audio frames (TTS output)
- `stt.transcript.v1`  
  - TranscriptPartial, TranscriptFinal
- `agent.events.v1`  
  - AgentPlan, AgentToolCallRequested, AgentResponseText
- `tools.events.v1`  
  - ToolCallResult, ToolCallError
- `rag.events.v1`  
  - RagQuery, RagResult
- `platform.metrics.v1`  
  - Latency, queue depth, drop counters, errors

## Partitioning / Ordering
- Partition key: `sessionId` (callId or conversationId)
- Guarantees per-session ordering within a partition
- Enables replay for debugging

---

# Services (Spring Boot microservices)

## 1) edge-gateway-svc (local simulator first)
Responsibilities:
- REST API to start a call: `POST /calls` -> returns callId
- Streams audio frames into Kafka `media.frames.in.v1`
- Subscribes to `media.frames.out.v1` to receive "played" audio frames
- Emits `CallStarted/CallEnded` to `call.lifecycle.v1`
Local simulation options:
- Use prerecorded WAV -> chunk into frames
- Or generate synthetic tone frames
- Or simplest: skip raw audio and publish "utterance frames" (text-as-audio) in early stage

## 2) session-router-svc
Responsibilities:
- Receives call/message start events (or HTTP calls)
- Assigns session ownership:
  - simplest local: consistent hashing of sessionId -> orchestrator instanceId
- Writes `SessionAssigned` event (can be embedded in CallStarted metadata)
- Enforces tenantId propagation
Note: In local MVP, we can fold router into orchestrator; but keeping it separate proves the platform pattern.

## 3) orchestrator-svc (Turn Manager)
Responsibilities:
- Per-session state machine (LISTENING, THINKING, SPEAKING, WAITING_TOOL, TRANSFERRING, ENDED)
- Consumes:
  - call lifecycle events
  - transcript events
  - tool results
- Produces:
  - tool call requests
  - agent response text
  - tts requests
Key features to demonstrate:
- Turn detection:
  - use TranscriptFinal as “end of turn” in MVP
  - later add silence timer + VAD events
- Barge-in:
  - if SPEAKING and new TranscriptPartial arrives -> emit StopTTS + transition to LISTENING
- Degradation:
  - if LLM/tool slow -> respond with fallback phrase or transfer

## 4) stt-svc (mock first)
Responsibilities:
- Consumes inbound media frames
- Emits transcript events
Mock behavior:
- Option A (fastest): inbound frames are actually text chunks; STT just wraps into TranscriptFinal
- Option B: map a prerecorded audio to predefined transcript timeline (deterministic)
Later:
- plug a real STT provider (or open-source model) behind same interface

## 5) tts-svc (mock first)
Responsibilities:
- Consumes AgentResponseText
- Emits outbound audio frames
Mock behavior:
- convert text -> "audio frames" as bytes (not real audio)
- optionally generate a WAV with a simple TTS engine later
Later:
- plug real TTS provider behind same interface

## 6) tool-gateway-svc (mock first)
Responsibilities:
- Exposes tool endpoints to orchestrator (sync HTTP) OR tool-requests via Kafka (async)
- Provides:
  - `getCustomer`
  - `getOrderStatus`
  - `createTicket`
Mock behavior:
- in-memory H2 dataset with tenantId scoping
Later:
- replace with real DB or external connectors

## 7) rag-svc (later)
Responsibilities:
- Ingest docs (local folder)
- Embed (open-source embedding model or external API later)
- Vector search (pgvector/OpenSearch/FAISS)
- Rerank optional
Output:
- `RagResult` with snippet + sourceId + confidence

## 8) demo-ui (optional but helpful)
- Minimal web UI:
  - Start call
  - Send message
  - See live transcript + agent responses + state transitions

---

# Shared Contracts (must be stable early)

## Core identifiers
- `tenantId` (string)
- `sessionId` (string) -> callId or conversationId
- `eventId` (uuid)
- `seq` (long) per session (optional early, valuable later)
- `timestamp` (epoch ms)

## Event envelope
```json
{
  "eventId": "uuid",
  "type": "TranscriptFinal",
  "tenantId": "t1",
  "sessionId": "call-123",
  "timestamp": 1730000000000,
  "payload": { }
}

## Local startup
```bash
./scripts/up.sh
```

## Run services
```bash
./gradlew :edge-gateway-svc:bootRun
```

## Kafka UI
http://localhost:8088
