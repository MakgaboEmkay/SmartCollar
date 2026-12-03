CREATE TABLE fcm_device_registrations (
    device_id BIGINT NOT NULL AUTO_INCREMENT,
    user_id BIGINT NOT NULL,
    installation_id VARCHAR(64) NOT NULL,
    platform VARCHAR(8) NOT NULL,
    registration_target_ciphertext VARBINARY(4096) NULL,
    registration_target_hash VARBINARY(32) NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    registered_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    last_seen_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    deactivated_at TIMESTAMP(6) NULL,
    PRIMARY KEY (device_id),
    UNIQUE KEY uq_fcm_device_user_installation (user_id, installation_id),
    UNIQUE KEY uq_fcm_device_target_hash (registration_target_hash),
    KEY idx_fcm_device_user_active (user_id, active, last_seen_at),
    CONSTRAINT fk_fcm_device_user
        FOREIGN KEY (user_id) REFERENCES users (id)
        ON DELETE CASCADE,
    CONSTRAINT chk_fcm_device_platform
        CHECK (platform IN ('ANDROID', 'WEB', 'IOS')),
    CONSTRAINT chk_fcm_device_active_time
        CHECK ((active = TRUE AND deactivated_at IS NULL)
            OR (active = FALSE AND deactivated_at IS NOT NULL)),
    CONSTRAINT chk_fcm_device_registration_target_state
        CHECK ((active = TRUE AND registration_target_ciphertext IS NOT NULL
                AND registration_target_hash IS NOT NULL)
            OR (active = FALSE AND registration_target_ciphertext IS NULL
                AND registration_target_hash IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE smart_response_push_deliveries (
    push_delivery_id BIGINT NOT NULL AUTO_INCREMENT,
    notification_id BIGINT NOT NULL,
    device_id BIGINT NOT NULL,
    idempotency_key VARCHAR(200) NOT NULL,
    status VARCHAR(16) NOT NULL,
    attempt_count INT NOT NULL DEFAULT 0,
    next_attempt_at TIMESTAMP(6) NOT NULL,
    lease_until TIMESTAMP(6) NULL,
    provider_message_id VARCHAR(256) NULL,
    submitted_at TIMESTAMP(6) NULL,
    received_at TIMESTAMP(6) NULL,
    opened_at TIMESTAMP(6) NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (push_delivery_id),
    UNIQUE KEY uq_sr_push_notification_device (notification_id, device_id),
    UNIQUE KEY uq_sr_push_idempotency (idempotency_key),
    KEY idx_sr_push_delivery_due (status, next_attempt_at, push_delivery_id),
    CONSTRAINT fk_sr_push_delivery_notification
        FOREIGN KEY (notification_id) REFERENCES smart_response_notifications (notification_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_sr_push_delivery_device
        FOREIGN KEY (device_id) REFERENCES fcm_device_registrations (device_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_sr_push_delivery_status
        CHECK (status IN ('QUEUED', 'SENDING', 'SUBMITTED', 'RECEIVED',
            'FAILED', 'UNKNOWN', 'CANCELLED')),
    CONSTRAINT chk_sr_push_delivery_attempt_count CHECK (attempt_count >= 0),
    CONSTRAINT chk_sr_push_submission_time CHECK (
        (status IN ('SUBMITTED', 'RECEIVED') AND submitted_at IS NOT NULL)
        OR status NOT IN ('SUBMITTED', 'RECEIVED')
    ),
    CONSTRAINT chk_sr_push_receipt_time CHECK (
        (status = 'RECEIVED' AND received_at IS NOT NULL)
        OR (status <> 'RECEIVED' AND received_at IS NULL)
    ),
    CONSTRAINT chk_sr_push_open_time CHECK (
        opened_at IS NULL OR received_at IS NOT NULL
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE smart_response_push_attempts (
    push_attempt_id BIGINT NOT NULL AUTO_INCREMENT,
    push_delivery_id BIGINT NOT NULL,
    attempt_number INT NOT NULL,
    outcome VARCHAR(24) NOT NULL,
    result_code VARCHAR(40) NULL,
    provider_message_id VARCHAR(256) NULL,
    started_at TIMESTAMP(6) NOT NULL,
    completed_at TIMESTAMP(6) NULL,
    PRIMARY KEY (push_attempt_id),
    UNIQUE KEY uq_sr_push_attempt_number (push_delivery_id, attempt_number),
    KEY idx_sr_push_attempt_history (push_delivery_id, started_at, push_attempt_id),
    CONSTRAINT fk_sr_push_attempt_delivery
        FOREIGN KEY (push_delivery_id)
        REFERENCES smart_response_push_deliveries (push_delivery_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_sr_push_attempt_outcome
        CHECK (outcome IN ('STARTED', 'SUBMITTED', 'RECEIVED',
            'RETRYABLE_FAILURE', 'FINAL_FAILURE', 'UNKNOWN', 'INTERRUPTED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
