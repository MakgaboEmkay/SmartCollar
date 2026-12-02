CREATE TABLE herd_guardian_baselines (
    baseline_id BIGINT NOT NULL AUTO_INCREMENT,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    algorithm_version VARCHAR(32) NOT NULL,
    window_start TIMESTAMP(6) NOT NULL,
    window_end TIMESTAMP(6) NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (baseline_id),
    UNIQUE KEY uq_hg_baseline_animal_farm (animal_id, farm_id),
    CONSTRAINT fk_hg_baseline_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_hg_baseline_window CHECK (window_end >= window_start)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE herd_guardian_baseline_metrics (
    metric_id BIGINT NOT NULL AUTO_INCREMENT,
    baseline_id BIGINT NOT NULL,
    metric_name VARCHAR(40) NOT NULL,
    hour_of_day_utc TINYINT UNSIGNED NOT NULL DEFAULT 24,
    category_value VARCHAR(16) NOT NULL DEFAULT '',
    sample_count INT UNSIGNED NOT NULL DEFAULT 0,
    occurrence_count INT UNSIGNED NOT NULL DEFAULT 0,
    median_value DECIMAL(20, 8) NULL,
    mad_value DECIMAL(20, 8) NULL,
    lower_bound DECIMAL(20, 8) NULL,
    upper_bound DECIMAL(20, 8) NULL,
    center_latitude DECIMAL(9, 6) NULL,
    center_longitude DECIMAL(9, 6) NULL,
    PRIMARY KEY (metric_id),
    UNIQUE KEY uq_hg_baseline_metric (baseline_id, metric_name, hour_of_day_utc, category_value),
    CONSTRAINT fk_hg_baseline_metric_baseline
        FOREIGN KEY (baseline_id) REFERENCES herd_guardian_baselines (baseline_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_hg_baseline_metric_hour CHECK (hour_of_day_utc BETWEEN 0 AND 24),
    CONSTRAINT chk_hg_baseline_metric_occurrence CHECK (occurrence_count <= sample_count),
    CONSTRAINT chk_hg_baseline_metric_bounds
        CHECK (lower_bound IS NULL OR upper_bound IS NULL OR upper_bound >= lower_bound),
    CONSTRAINT chk_hg_baseline_metric_center
        CHECK ((center_latitude IS NULL AND center_longitude IS NULL)
            OR (center_latitude IS NOT NULL AND center_longitude IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE herd_guardian_detections (
    detection_id BIGINT NOT NULL AUTO_INCREMENT,
    reading_id BIGINT NOT NULL,
    event_uuid CHAR(36) NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    category VARCHAR(40) NOT NULL,
    observed_value VARCHAR(64) NOT NULL,
    unit VARCHAR(24) NOT NULL,
    expected_median DECIMAL(20, 8) NULL,
    expected_lower_bound DECIMAL(20, 8) NULL,
    expected_upper_bound DECIMAL(20, 8) NULL,
    deviation_magnitude DECIMAL(20, 8) NULL,
    severity VARCHAR(16) NOT NULL,
    confidence VARCHAR(16) NOT NULL,
    supporting_sample_count INT UNSIGNED NOT NULL,
    measured_at TIMESTAMP(6) NOT NULL,
    detected_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    historical BOOLEAN NOT NULL DEFAULT FALSE,
    explanation VARCHAR(1000) NOT NULL,
    PRIMARY KEY (detection_id),
    UNIQUE KEY uq_hg_detection_reading_category (reading_id, category),
    KEY idx_hg_detection_farm_animal_time (farm_id, animal_id, detected_at),
    CONSTRAINT fk_hg_detection_reading
        FOREIGN KEY (reading_id) REFERENCES collar_telemetry_readings (reading_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_hg_detection_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_hg_detection_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_hg_detection_severity
        CHECK (severity IN ('INFORMATIONAL', 'MODERATE', 'HIGH')),
    CONSTRAINT chk_hg_detection_confidence
        CHECK (confidence IN ('LOW', 'MODERATE', 'HIGH')),
    CONSTRAINT chk_hg_detection_sample_count CHECK (supporting_sample_count > 0),
    CONSTRAINT chk_hg_detection_expected_bounds
        CHECK (expected_lower_bound IS NULL OR expected_upper_bound IS NULL
            OR expected_upper_bound >= expected_lower_bound)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE herd_guardian_alerts (
    alert_id BIGINT NOT NULL AUTO_INCREMENT,
    detection_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    state VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    acknowledged_at TIMESTAMP(6) NULL,
    resolved_at TIMESTAMP(6) NULL,
    PRIMARY KEY (alert_id),
    UNIQUE KEY uq_hg_alert_detection (detection_id),
    KEY idx_hg_alert_farm_state_created (farm_id, state, created_at),
    KEY idx_hg_alert_farm_animal_created (farm_id, animal_id, created_at),
    CONSTRAINT fk_hg_alert_detection
        FOREIGN KEY (detection_id) REFERENCES herd_guardian_detections (detection_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_hg_alert_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_hg_alert_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_hg_alert_state CHECK (state IN ('ACTIVE', 'ACKNOWLEDGED', 'RESOLVED')),
    CONSTRAINT chk_hg_alert_timestamps
        CHECK ((acknowledged_at IS NULL OR acknowledged_at >= created_at)
            AND (resolved_at IS NULL OR resolved_at >= created_at))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE herd_guardian_alert_responses (
    response_id BIGINT NOT NULL AUTO_INCREMENT,
    alert_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    action VARCHAR(16) NOT NULL,
    note VARCHAR(1000) NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (response_id),
    KEY idx_hg_alert_response_alert_created (alert_id, created_at),
    CONSTRAINT fk_hg_alert_response_alert
        FOREIGN KEY (alert_id) REFERENCES herd_guardian_alerts (alert_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_hg_alert_response_user
        FOREIGN KEY (user_id) REFERENCES users (id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_hg_alert_response_action
        CHECK (action IN ('ACKNOWLEDGE', 'RESOLVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
