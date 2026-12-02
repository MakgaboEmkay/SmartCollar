CREATE TABLE herd_guardian_ml_assessments (
    assessment_id BIGINT NOT NULL AUTO_INCREMENT,
    reading_id BIGINT NOT NULL,
    event_uuid CHAR(36) NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    assignment_id BIGINT NOT NULL,
    status VARCHAR(32) NOT NULL,
    failure_code VARCHAR(40) NULL,
    model_version VARCHAR(64) NULL,
    anomaly_score DECIMAL(20, 12) NULL,
    risk_category VARCHAR(32) NULL,
    feature_deviations_json TEXT NULL,
    explanation VARCHAR(4096) NULL,
    data_origin VARCHAR(16) NOT NULL,
    training_data_origin VARCHAR(16) NULL,
    training_dataset_version VARCHAR(80) NULL,
    training_sample_count INT UNSIGNED NULL,
    calibrated_probability BOOLEAN NULL,
    model_trained_at TIMESTAMP(6) NULL,
    training_period_start TIMESTAMP(6) NULL,
    training_period_end TIMESTAMP(6) NULL,
    measured_at TIMESTAMP(6) NOT NULL,
    received_at TIMESTAMP(6) NOT NULL,
    assessed_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (assessment_id),
    UNIQUE KEY uq_hg_ml_assessment_reading (reading_id),
    KEY idx_hg_ml_assessment_farm_animal_time (farm_id, animal_id, measured_at),
    CONSTRAINT fk_hg_ml_assessment_reading
        FOREIGN KEY (reading_id) REFERENCES collar_telemetry_readings (reading_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_hg_ml_assessment_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_hg_ml_assessment_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_hg_ml_assessment_status CHECK (
        status IN ('COMPLETED', 'INSUFFICIENT_HISTORY', 'MODEL_NOT_READY',
            'MODEL_STALE', 'SERVICE_UNAVAILABLE', 'INVALID_RESPONSE')),
    CONSTRAINT chk_hg_ml_assessment_origin CHECK (data_origin = 'PHYSICAL'),
    CONSTRAINT chk_hg_ml_assessment_training_origin CHECK (
        training_data_origin IS NULL OR training_data_origin = 'PHYSICAL'),
    CONSTRAINT chk_hg_ml_assessment_score CHECK (anomaly_score IS NULL OR anomaly_score >= 0),
    CONSTRAINT chk_hg_ml_assessment_probability CHECK (
        calibrated_probability IS NULL OR calibrated_probability = FALSE)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

ALTER TABLE herd_guardian_detections
    ADD COLUMN ml_assessment_id BIGINT NULL,
    ADD UNIQUE KEY uq_hg_detection_ml_assessment (ml_assessment_id),
    ADD CONSTRAINT fk_hg_detection_ml_assessment
        FOREIGN KEY (ml_assessment_id) REFERENCES herd_guardian_ml_assessments (assessment_id)
        ON DELETE RESTRICT;
