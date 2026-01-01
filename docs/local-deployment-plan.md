# Local Deployment Plan – AI-Ready Real-Time Voice & Messaging Platform

This document defines how to **build, run, and iterate on the platform locally** in a way that mirrors eventual AWS deployment.  
The goal is **one-command startup**, fast iteration, and deterministic behavior for debugging and demos.

---

## 1. Local Deployment Goals

- One command to bring up all infrastructure dependencies
- Services runnable either:
  - fully in Docker Compose, or
  - infra in Docker + services on host (preferred for development)
- Same contracts, topics, and ports as future AWS deployment
- Easy reset and replay for debugging event flows
- Visibility into Kafka topics, Redis state, and service health

---

## 2. Local Runtime Stack

### Infrastructure (Docker Compose)
- **Kafka** (KRaft mode)
- **Redis**
- **Kafka UI** (topic inspection, offsets, replay)
- **Postgres + pgvector** (optional – Stage 7+ only)

### Application Services (Spring Boot)
- edge-gateway-svc
- session-router-svc
- orchestrator-svc
- stt-svc
- tts-svc
- tool-gateway-svc
- rag-svc (later stages)

Each service is independently runnable and stateless except where noted.

---

## 3. Repository Layout (Local-First)

```text
repo-root/
├── platform-contracts/
├── edge-gateway-svc/
├── session-router-svc/
├── orchestrator-svc/
├── stt-svc/
├── tts-svc/
├── tool-gateway-svc/
├── rag-svc/                  # stage 7+
├── infra/
│   └── compose/
│       ├── docker-compose.yml
│       ├── kafka/
│       ├── redis/
│       └── postgres/          # optional
├── scripts/
│   ├── up.sh
│   ├── down.sh
│   ├── reset.sh
│   └── seed-data.sh
└── README.md

## 4. Docker Compose – Infrastructure Only

Design principle: infra runs in Docker, services run on host by default.

### Services in docker-compose.yml

- kafka
- kafka-ui
- redis
- postgres (disabled by default)

### Ports (fixed, predictable)

| Service | Port |
|---------|------|
| Kafka | 9092 |
| Kafka UI | 8088 |
| Redis | 6379 |
| Postgres | 5432 |

## 5. Local Environment Configuration

### Common environment variables (all services)

```
SPRING_PROFILES_ACTIVE=local
KAFKA_BOOTSTRAP_SERVERS=localhost:9092
REDIS_HOST=localhost
REDIS_PORT=6379
PLATFORM_ENV=local
```

### Service-specific examples

```
SERVICE_NAME=orchestrator-svc
SERVICE_INSTANCE_ID=orch-1
```

Session ownership is derived from SERVICE_INSTANCE_ID.

## 6. Service Startup Order (Local)

### Required order

- Kafka
- Redis
- Kafka UI
- Application services (any order after infra)

### Scripts

```
./scripts/up.sh        # starts infra
./scripts/down.sh      # stops infra
./scripts/reset.sh     # nukes topics, redis state, local volumes
```

## 7. Running Services Locally (Recommended)

Each service runs as a normal Spring Boot app:

```bash
./gradlew :orchestrator-svc:bootRun
./gradlew :stt-svc:bootRun
./gradlew :tts-svc:bootRun
```

### Advantages:

- Fast restarts
- Breakpoints/debugger
- Hot reload (DevTools if desired)

## 8. Kafka Topic Management (Local)

### Topic creation strategy

- Topics auto-created for early stages
- Explicit topic creation script added later (Stage 3+)

### Naming

All topics are versioned:

- call.lifecycle.v1
- media.frames.in.v1
- media.frames.out.v1
- stt.transcript.v1
- agent.events.v1
- tools.events.v1
- rag.events.v1
- platform.metrics.v1

### Inspection

**Kafka UI:**

http://localhost:8088

**Used to:**

- Inspect events
- Verify partitioning by sessionId
- Replay messages for debugging

## 9. Local Session State

### Redis Usage

Key pattern:

```
session:{sessionId}
```

### Stored fields

- tenantId
- currentState
- assignedInstanceId
- lastTranscriptSeq
- ttl

### TTL Strategy

Sessions expire automatically after call end + grace period

Prevents memory leaks during testing

## 10. Local Audio & Streaming Simulation

### Audio Strategy (Early Stages)

- No real audio
- "Audio frames" are text payloads or byte placeholders
- Deterministic, replayable behavior

### Transition Path

Replace mock STT/TTS internals without changing:

- Kafka topics
- Event contracts
- Orchestrator logic

## 11. Local Metrics & Observability

### Metrics Emission

All services emit metrics events to platform.metrics.v1

Examples:

- processing latency
- queue depth
- dropped frames
- circuit breaker open/close

### Logs

Structured JSON logs

Always include:

- tenantId
- sessionId
- eventId
- serviceName

## 12. Reset & Replay Workflow

### Reset Everything

```bash
./scripts/reset.sh
```

- Deletes Kafka topics
- Flushes Redis
- Clears Postgres (if enabled)

### Replay Scenario

- Re-produce bugs by replaying Kafka topics
- Restart orchestrator with clean state
- Consume from earlier offsets

## 13. Local Failure Simulation

Supported local chaos experiments:

- Kill a service (Ctrl-C)
- Introduce artificial sleep in STT/TTS
- Pause Kafka consumer
- Reduce Redis availability

Used to validate:

- Circuit breakers
- Degradation paths
- Session recovery

## 14. Parity With AWS Deployment

Local → AWS mapping is direct:

| Local | AWS |
|-------|-----|
| Kafka | MSK |
| Redis | ElastiCache |
| Docker | EKS |
| Env vars | ConfigMaps/Secrets |
| Kafka UI | MSK + custom UI |

No code changes required - only configuration.

## 15. Definition of "Local-Ready"

Local deployment is considered ready when:

All infra starts with one command

Any service can be restarted independently

End-to-end call loop works (Stage 4)

Events, state, and metrics are observable

System can be reset and replayed deterministically