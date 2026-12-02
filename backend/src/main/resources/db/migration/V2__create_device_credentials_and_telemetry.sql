CREATE TABLE device_credentials (
    credential_id CHAR(36) NOT NULL,
    collar_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    credential_hash BINARY(32) NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    expires_at TIMESTAMP(6) NULL,
    revoked_at TIMESTAMP(6) NULL,
    last_used_at TIMESTAMP(6) NULL,
    PRIMARY KEY (credential_id),
    UNIQUE KEY uq_device_credentials_hash (credential_hash),
    KEY idx_device_credentials_collar_state (collar_id, farm_id, revoked_at, expires_at),
    CONSTRAINT fk_device_credentials_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_device_credentials_expiry
        CHECK (expires_at IS NULL OR expires_at > created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE collar_animal_assignments (
    assignment_id BIGINT NOT NULL AUTO_INCREMENT,
    collar_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    started_at TIMESTAMP(6) NOT NULL,
    ended_at TIMESTAMP(6) NULL,
    PRIMARY KEY (assignment_id),
    UNIQUE KEY uq_assignments_reference (assignment_id, collar_id, farm_id),
    KEY idx_assignments_collar_window (collar_id, farm_id, started_at, ended_at),
    KEY idx_assignments_animal_window (animal_id, farm_id, started_at, ended_at),
    CONSTRAINT fk_assignments_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_assignments_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_assignments_window
        CHECK (ended_at IS NULL OR ended_at > started_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE collar_telemetry_readings (
    reading_id BIGINT NOT NULL AUTO_INCREMENT,
    event_uuid CHAR(36) NOT NULL,
    collar_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    assignment_id BIGINT NULL,
    data_origin VARCHAR(16) NOT NULL,
    measured_at TIMESTAMP(6) NOT NULL,
    received_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    gps_latitude DECIMAL(9, 6) NULL,
    gps_longitude DECIMAL(9, 6) NULL,
    gps_fix_status VARCHAR(16) NULL,
    activity_percent DECIMAL(5, 2) NULL,
    movement_state VARCHAR(16) NULL,
    temperature_c DECIMAL(5, 2) NULL,
    battery_percent DECIMAL(5, 2) NULL,
    battery_condition VARCHAR(16) NULL,
    lora_communication_status VARCHAR(20) NULL,
    lora_rssi_dbm SMALLINT NULL,
    esp32_status VARCHAR(16) NULL,
    schema_version SMALLINT NOT NULL DEFAULT 1,
    PRIMARY KEY (reading_id),
    UNIQUE KEY uq_telemetry_collar_event (collar_id, event_uuid),
    KEY idx_telemetry_farm_collar_measured (farm_id, collar_id, measured_at),
    KEY idx_telemetry_received_at (received_at),
    KEY idx_telemetry_assignment_measured (assignment_id, measured_at),
    CONSTRAINT fk_telemetry_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_telemetry_assignment_reference
        FOREIGN KEY (assignment_id, collar_id, farm_id)
        REFERENCES collar_animal_assignments (assignment_id, collar_id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_telemetry_origin
        CHECK (data_origin IN ('SIMULATED', 'PHYSICAL')),
    CONSTRAINT chk_telemetry_gps_pair
        CHECK ((gps_latitude IS NULL AND gps_longitude IS NULL)
            OR (gps_latitude IS NOT NULL AND gps_longitude IS NOT NULL)),
    CONSTRAINT chk_telemetry_latitude
        CHECK (gps_latitude IS NULL OR gps_latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_telemetry_longitude
        CHECK (gps_longitude IS NULL OR gps_longitude BETWEEN -180 AND 180),
    CONSTRAINT chk_telemetry_gps_fix_status
        CHECK (gps_fix_status IS NULL OR gps_fix_status IN ('NO_FIX', 'FIX_2D', 'FIX_3D', 'UNKNOWN')),
    CONSTRAINT chk_telemetry_activity_percent
        CHECK (activity_percent IS NULL OR activity_percent BETWEEN 0 AND 100),
    CONSTRAINT chk_telemetry_movement_state
        CHECK (movement_state IS NULL OR movement_state IN ('RESTING', 'WALKING', 'ACTIVE', 'UNKNOWN')),
    CONSTRAINT chk_telemetry_battery_percent
        CHECK (battery_percent IS NULL OR battery_percent BETWEEN 0 AND 100),
    CONSTRAINT chk_telemetry_battery_condition
        CHECK (battery_condition IS NULL OR battery_condition IN ('NORMAL', 'LOW', 'CRITICAL', 'UNKNOWN')),
    CONSTRAINT chk_telemetry_lora_status
        CHECK (lora_communication_status IS NULL
            OR lora_communication_status IN ('CONNECTED', 'DEGRADED', 'DISCONNECTED', 'UNKNOWN')),
    CONSTRAINT chk_telemetry_lora_rssi
        CHECK (lora_rssi_dbm IS NULL OR lora_rssi_dbm BETWEEN -200 AND 0),
    CONSTRAINT chk_telemetry_esp32_status
        CHECK (esp32_status IS NULL OR esp32_status IN ('OK', 'WARNING', 'ERROR', 'OFFLINE', 'UNKNOWN')),
    CONSTRAINT chk_telemetry_schema_version
        CHECK (schema_version > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
