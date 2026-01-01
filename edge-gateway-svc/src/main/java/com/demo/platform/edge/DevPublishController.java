package com.demo.platform.edge;

import com.demo.platform.contracts.EventEnvelope;
import com.demo.platform.contracts.Topics;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.Map;

@RestController
@RequestMapping("/dev")
public class DevPublishController {

    private final KafkaTemplate<String, EventEnvelope> kafkaTemplate;

    public DevPublishController(KafkaTemplate<String, EventEnvelope> kafkaTemplate) {
        this.kafkaTemplate = kafkaTemplate;
    }

    @PostMapping("/publishTest")
    public Map<String, Object> publishTest(
            @RequestParam(defaultValue = "t1") String tenantId,
            @RequestParam(defaultValue = "call-123") String sessionId
    ) {
        Map<String, Object> payload = new HashMap<>();
        payload.put("message", "hello-from-edge-gateway");
        payload.put("service", "edge-gateway-svc");

        EventEnvelope envelope =
                EventEnvelope.of("DevTestEvent", tenantId, sessionId, payload);

        kafkaTemplate.send(Topics.METRICS, sessionId, envelope);

        return Map.of(
                "status", "published",
                "topic", Topics.METRICS,
                "tenantId", tenantId,
                "sessionId", sessionId,
                "eventId", envelope.eventId().toString()
        );
    }
}
