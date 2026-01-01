#!/usr/bin/env bash
set -euo pipefail

GROUP_ID="com.demo.platform"
JAVA_VERSION=21
SPRING_BOOT_VERSION=3.2.1

########################################
# Helpers
########################################
pkg_to_path() {
  # Convert Java package to filesystem path: com.example.app -> com/example/app
  echo "$1" | tr '.' '/'
}

ensure_dir() {
  mkdir -p "$1"
}

########################################
# Directory structure (ALL dirs created up front)
########################################
ensure_dir platform-contracts/src/main/java/com/demo/platform/contracts
ensure_dir platform-contracts/src/main/resources

ensure_dir edge-gateway-svc/src/main/java/com/demo/platform/edge
ensure_dir edge-gateway-svc/src/main/resources

ensure_dir session-router-svc/src/main/java/com/demo/platform/router
ensure_dir session-router-svc/src/main/resources

ensure_dir orchestrator-svc/src/main/java/com/demo/platform/orchestrator
ensure_dir orchestrator-svc/src/main/resources

ensure_dir stt-svc/src/main/java/com/demo/platform/stt
ensure_dir stt-svc/src/main/resources

ensure_dir tts-svc/src/main/java/com/demo/platform/tts
ensure_dir tts-svc/src/main/resources

ensure_dir tool-gateway-svc/src/main/java/com/demo/platform/tools
ensure_dir tool-gateway-svc/src/main/resources

ensure_dir infra/compose
ensure_dir scripts

########################################
# Root Gradle files
########################################
cat > settings.gradle <<EOF
rootProject.name = "real-time-voice-messaging-platform-demo"

include(
  "platform-contracts",
  "edge-gateway-svc",
  "session-router-svc",
  "orchestrator-svc",
  "stt-svc",
  "tts-svc",
  "tool-gateway-svc"
)
EOF

cat > build.gradle <<EOF
plugins {
    id "java"
    id "org.springframework.boot" version "$SPRING_BOOT_VERSION" apply false
    id "io.spring.dependency-management" version "1.1.4" apply false
}

allprojects {
    group = "$GROUP_ID"
    version = "0.0.1-SNAPSHOT"

    repositories {
        mavenCentral()
    }
}

subprojects {
    apply plugin: "java"

    java {
        toolchain {
            languageVersion = JavaLanguageVersion.of($JAVA_VERSION)
        }
    }

    tasks.withType(JavaCompile).configureEach {
        options.encoding = "UTF-8"
    }

    tasks.withType(Test).configureEach {
        useJUnitPlatform()
    }
}
EOF

cat > gradle.properties <<EOF
org.gradle.jvmargs=-Xmx2g -Dfile.encoding=UTF-8
org.gradle.parallel=true
EOF

########################################
# platform-contracts module
########################################
cat > platform-contracts/build.gradle <<'EOF'
plugins {
    id "java-library"
}

dependencies {
    api "com.fasterxml.jackson.core:jackson-databind"
}
EOF

cat > platform-contracts/src/main/java/com/demo/platform/contracts/EventEnvelope.java <<'EOF'
package com.demo.platform.contracts;

import java.time.Instant;
import java.util.Map;
import java.util.UUID;

public record EventEnvelope(
        UUID eventId,
        String type,
        String tenantId,
        String sessionId,
        Instant timestamp,
        Map<String, Object> payload
) {
    public static EventEnvelope of(String type, String tenantId, String sessionId, Map<String, Object> payload) {
        return new EventEnvelope(
                UUID.randomUUID(),
                type,
                tenantId,
                sessionId,
                Instant.now(),
                payload
        );
    }
}
EOF

cat > platform-contracts/src/main/java/com/demo/platform/contracts/Topics.java <<'EOF'
package com.demo.platform.contracts;

public final class Topics {

    private Topics() {}

    public static final String CALL_LIFECYCLE = "call.lifecycle.v1";
    public static final String MEDIA_IN = "media.frames.in.v1";
    public static final String MEDIA_OUT = "media.frames.out.v1";
    public static final String STT_TRANSCRIPT = "stt.transcript.v1";
    public static final String AGENT_EVENTS = "agent.events.v1";
    public static final String TOOLS_EVENTS = "tools.events.v1";
    public static final String METRICS = "platform.metrics.v1";
}
EOF

########################################
# Spring Boot service skeleton generator (FIXED)
########################################
create_service () {
  local SERVICE_NAME="$1"
  local PACKAGE="$2"
  local PACKAGE_PATH
  PACKAGE_PATH="$(pkg_to_path "$PACKAGE")"

  ensure_dir "$SERVICE_NAME/src/main/java/$PACKAGE_PATH"
  ensure_dir "$SERVICE_NAME/src/main/resources"

  cat > "$SERVICE_NAME/build.gradle" <<EOF
plugins {
    id "org.springframework.boot"
    id "io.spring.dependency-management"
}

dependencies {
    implementation project(":platform-contracts")
    implementation "org.springframework.boot:spring-boot-starter-web"
    implementation "org.springframework.boot:spring-boot-starter-actuator"
    implementation "org.springframework.kafka:spring-kafka"
    testImplementation "org.springframework.boot:spring-boot-starter-test"
}
EOF

  cat > "$SERVICE_NAME/src/main/java/$PACKAGE_PATH/Application.java" <<EOF
package $PACKAGE;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class Application {

    public static void main(String[] args) {
        SpringApplication.run(Application.class, args);
    }
}
EOF

  cat > "$SERVICE_NAME/src/main/resources/application.yml" <<EOF
spring:
  application:
    name: $SERVICE_NAME
  kafka:
    bootstrap-servers: \${KAFKA_BOOTSTRAP_SERVERS:localhost:9092}

management:
  endpoints:
    web:
      exposure:
        include: health,info
EOF
}

create_service edge-gateway-svc com.demo.platform.edge
create_service session-router-svc com.demo.platform.router
create_service orchestrator-svc com.demo.platform.orchestrator
create_service stt-svc com.demo.platform.stt
create_service tts-svc com.demo.platform.tts
create_service tool-gateway-svc com.demo.platform.tools

########################################
# Docker Compose (infra only)
########################################
cat > infra/compose/docker-compose.yml <<'EOF'
version: "3.9"

services:
  kafka:
    image: bitnami/kafka:3.6
    ports:
      - "9092:9092"
    environment:
      - KAFKA_CFG_NODE_ID=1
      - KAFKA_CFG_PROCESS_ROLES=broker,controller
      - KAFKA_CFG_CONTROLLER_QUORUM_VOTERS=1@kafka:9093
      - KAFKA_CFG_LISTENERS=PLAINTEXT://:9092,CONTROLLER://:9093
      - KAFKA_CFG_ADVERTISED_LISTENERS=PLAINTEXT://localhost:9092
      - KAFKA_CFG_LISTENER_SECURITY_PROTOCOL_MAP=PLAINTEXT:PLAINTEXT,CONTROLLER:PLAINTEXT
      - KAFKA_CFG_CONTROLLER_LISTENER_NAMES=CONTROLLER
      - ALLOW_PLAINTEXT_LISTENER=yes

  redis:
    image: redis:7
    ports:
      - "6379:6379"

  kafka-ui:
    image: provectuslabs/kafka-ui
    ports:
      - "8088:8080"
    environment:
      KAFKA_CLUSTERS_0_NAME: local
      KAFKA_CLUSTERS_0_BOOTSTRAPSERVERS: kafka:9092
EOF

########################################
# Helper scripts
########################################
cat > scripts/up.sh <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
docker compose -f infra/compose/docker-compose.yml up -d
EOF

cat > scripts/down.sh <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
docker compose -f infra/compose/docker-compose.yml down
EOF

cat > scripts/reset.sh <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
docker compose -f infra/compose/docker-compose.yml down -v
EOF

chmod +x scripts/*.sh

########################################
# README (write, not append)
########################################
cat >> README.md <<EOF

## Local startup
\`\`\`bash
./scripts/up.sh
\`\`\`

## Run services
\`\`\`bash
./gradlew :edge-gateway-svc:bootRun
\`\`\`

## Kafka UI
http://localhost:8088
EOF

echo "✔ Project skeleton created successfully"
