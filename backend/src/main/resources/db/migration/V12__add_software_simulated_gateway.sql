CREATE TABLE simulated_gateways (
    gateway_id CHAR(36) NOT NULL,
    farm_id BIGINT NOT NULL,
    name VARCHAR(120) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_by BIGINT NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (gateway_id),
    UNIQUE KEY uq_simulated_gateway_id_farm (gateway_id, farm_id),
    KEY idx_simulated_gateway_farm_active (farm_id, is_active, created_at),
    CONSTRAINT fk_simulated_gateway_farm
        FOREIGN KEY (farm_id) REFERENCES farms (id) ON DELETE RESTRICT,
    CONSTRAINT fk_simulated_gateway_created_by
        FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE simulated_gateway_collar_assignments (
    assignment_id BIGINT NOT NULL AUTO_INCREMENT,
    gateway_id CHAR(36) NOT NULL,
    farm_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    assigned_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (assignment_id),
    UNIQUE KEY uq_sim_gateway_collar (gateway_id, collar_id),
    UNIQUE KEY uq_sim_gateway_collar_farm (gateway_id, farm_id, collar_id),
    UNIQUE KEY uq_sim_gateway_collar_assignment (collar_id),
    KEY idx_sim_gateway_assignment_farm (farm_id, gateway_id),
    CONSTRAINT fk_sim_gateway_assignment_gateway
        FOREIGN KEY (gateway_id, farm_id)
        REFERENCES simulated_gateways (gateway_id, farm_id) ON DELETE RESTRICT,
    CONSTRAINT fk_sim_gateway_assignment_collar
        FOREIGN KEY (collar_id, farm_id)
        REFERENCES collars (id, farm_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

ALTER TABLE simulated_gateway_health
    ADD COLUMN gateway_id CHAR(36) NULL,
    ADD COLUMN local_event_count INT NOT NULL DEFAULT 0,
    ADD COLUMN synchronization_failure_count INT NOT NULL DEFAULT 0,
    ADD KEY idx_sim_gateway_health_gateway_reported (gateway_id, last_reported_at),
    ADD CONSTRAINT fk_sim_gateway_health_assignment
        FOREIGN KEY (gateway_id, collar_id)
        REFERENCES simulated_gateway_collar_assignments (gateway_id, collar_id)
        ON DELETE RESTRICT,
    ADD CONSTRAINT chk_sim_gateway_health_local_event_count
        CHECK (local_event_count >= 0),
    ADD CONSTRAINT chk_sim_gateway_health_sync_failure_count
        CHECK (synchronization_failure_count >= 0);

CREATE TABLE simulated_gateway_rejected_readings (
    rejection_id BIGINT NOT NULL AUTO_INCREMENT,
    gateway_id CHAR(36) NOT NULL,
    farm_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    event_uuid CHAR(36) NOT NULL,
    reason_code VARCHAR(40) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'REJECTED',
    last_reported_at TIMESTAMP(6) NOT NULL,
    PRIMARY KEY (rejection_id),
    UNIQUE KEY uq_sim_gateway_rejected_event (collar_id, event_uuid),
    KEY idx_sim_gateway_rejected_status (gateway_id, farm_id, status, last_reported_at),
    CONSTRAINT fk_sim_gateway_rejected_assignment
        FOREIGN KEY (gateway_id, collar_id)
        REFERENCES simulated_gateway_collar_assignments (gateway_id, collar_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_sim_gateway_rejected_farm
        FOREIGN KEY (farm_id) REFERENCES farms (id) ON DELETE RESTRICT,
    CONSTRAINT chk_sim_gateway_rejected_reason
        CHECK (reason_code IN ('BACKEND_REJECTED', 'INCOMPLETE_RESPONSE', 'HTTP_CLIENT_ERROR')),
    CONSTRAINT chk_sim_gateway_rejected_status
        CHECK (status IN ('REJECTED', 'RETRY_REQUESTED', 'RETRYING', 'RESOLVED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE simulated_gateway_retry_commands (
    command_id CHAR(36) NOT NULL,
    gateway_id CHAR(36) NOT NULL,
    farm_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    event_uuid CHAR(36) NOT NULL,
    requested_by BIGINT NOT NULL,
    requested_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    status VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    applied_at TIMESTAMP(6) NULL,
    PRIMARY KEY (command_id),
    KEY idx_sim_gateway_retry_pending (gateway_id, collar_id, status, requested_at),
    CONSTRAINT fk_sim_gateway_retry_assignment
        FOREIGN KEY (gateway_id, collar_id)
        REFERENCES simulated_gateway_collar_assignments (gateway_id, collar_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_sim_gateway_retry_rejection
        FOREIGN KEY (collar_id, event_uuid)
        REFERENCES simulated_gateway_rejected_readings (collar_id, event_uuid)
        ON DELETE RESTRICT,
    CONSTRAINT fk_sim_gateway_retry_requester
        FOREIGN KEY (requested_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_sim_gateway_retry_status
        CHECK (status IN ('PENDING', 'APPLIED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE simulated_gateway_local_events (
    event_uuid CHAR(36) NOT NULL,
    gateway_id CHAR(36) NOT NULL,
    farm_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    event_type VARCHAR(48) NOT NULL,
    occurred_at TIMESTAMP(6) NOT NULL,
    received_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (event_uuid),
    KEY idx_sim_gateway_local_events_time (gateway_id, farm_id, occurred_at),
    CONSTRAINT fk_sim_gateway_local_event_assignment
        FOREIGN KEY (gateway_id, collar_id)
        REFERENCES simulated_gateway_collar_assignments (gateway_id, collar_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_sim_gateway_local_event_farm
        FOREIGN KEY (farm_id) REFERENCES farms (id) ON DELETE RESTRICT,
    CONSTRAINT chk_sim_gateway_local_event_type
        CHECK (event_type = 'SIMULATOR_TEST_ONLY')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
