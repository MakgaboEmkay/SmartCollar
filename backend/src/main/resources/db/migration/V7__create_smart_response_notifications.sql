ALTER TABLE herd_guardian_alerts
    ADD UNIQUE KEY uq_hg_alert_id_farm (alert_id, farm_id);

CREATE TABLE smart_response_notifications (
    notification_id BIGINT NOT NULL AUTO_INCREMENT,
    alert_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    recipient_user_id BIGINT NOT NULL,
    channel VARCHAR(16) NOT NULL,
    status VARCHAR(32) NOT NULL,
    escalation_step INT NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    scheduled_at TIMESTAMP(6) NOT NULL,
    next_attempt_at TIMESTAMP(6) NOT NULL,
    lease_until TIMESTAMP(6) NULL,
    attempt_count INT NOT NULL DEFAULT 0,
    read_at TIMESTAMP(6) NULL,
    confirmed_delivered_at TIMESTAMP(6) NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (notification_id),
    UNIQUE KEY uq_smart_response_idempotency (idempotency_key),
    UNIQUE KEY uq_smart_response_recipient_stage
        (alert_id, recipient_user_id, channel, escalation_step),
    KEY idx_smart_response_due (status, next_attempt_at, notification_id),
    KEY idx_smart_response_recipient (farm_id, recipient_user_id, created_at),
    KEY idx_smart_response_alert (farm_id, alert_id, created_at),
    CONSTRAINT fk_smart_response_alert_farm
        FOREIGN KEY (alert_id, farm_id)
        REFERENCES herd_guardian_alerts (alert_id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_smart_response_recipient
        FOREIGN KEY (recipient_user_id) REFERENCES users (id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_smart_response_channel
        CHECK (channel IN ('IN_APP', 'SMS', 'VOICE_CALL')),
    CONSTRAINT chk_smart_response_status
        CHECK (status IN ('AVAILABLE', 'QUEUED', 'SENDING', 'DELIVERED',
            'FAILED', 'CANCELLED', 'BLOCKED_NO_CONTACT')),
    CONSTRAINT chk_smart_response_stage CHECK (escalation_step >= 0),
    CONSTRAINT chk_smart_response_attempt_count CHECK (attempt_count >= 0),
    CONSTRAINT chk_smart_response_delivery_confirmation CHECK (
        (status = 'DELIVERED' AND confirmed_delivered_at IS NOT NULL)
        OR (status <> 'DELIVERED' AND confirmed_delivered_at IS NULL)
    ),
    CONSTRAINT chk_smart_response_read_channel CHECK (
        read_at IS NULL OR channel = 'IN_APP'
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE smart_response_notification_attempts (
    attempt_id BIGINT NOT NULL AUTO_INCREMENT,
    notification_id BIGINT NOT NULL,
    attempt_number INT NOT NULL,
    outcome VARCHAR(24) NOT NULL,
    result_code VARCHAR(40) NULL,
    started_at TIMESTAMP(6) NOT NULL,
    completed_at TIMESTAMP(6) NULL,
    PRIMARY KEY (attempt_id),
    UNIQUE KEY uq_smart_response_attempt_number (notification_id, attempt_number),
    KEY idx_smart_response_attempt_history (notification_id, started_at, attempt_id),
    CONSTRAINT fk_smart_response_attempt_notification
        FOREIGN KEY (notification_id)
        REFERENCES smart_response_notifications (notification_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_smart_response_attempt_outcome CHECK (
        outcome IN ('STARTED', 'DELIVERED', 'NOT_CONFIRMED',
            'RETRYABLE_FAILURE', 'FINAL_FAILURE', 'INTERRUPTED')
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
