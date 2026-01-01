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
