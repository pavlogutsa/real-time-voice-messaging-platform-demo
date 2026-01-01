package com.demo.platform.orchestrator;

import com.demo.platform.contracts.EventEnvelope;
import com.demo.platform.contracts.Topics;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;

@Component
public class MetricsListener {

    private static final Logger log =
            LoggerFactory.getLogger(MetricsListener.class);

    @KafkaListener(topics = Topics.METRICS, groupId = "orchestrator-local")
    public void onMetrics(EventEnvelope event) {
        log.info(
            "Consumed event: type={}, tenantId={}, sessionId={}, eventId={}, payload={}",
            event.type(),
            event.tenantId(),
            event.sessionId(),
            event.eventId(),
            event.payload()
        );
    }
}
