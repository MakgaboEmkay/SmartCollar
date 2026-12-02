ALTER TABLE herd_guardian_baselines
    ADD COLUMN latest_measurement_at TIMESTAMP(6) NULL AFTER window_end;

UPDATE herd_guardian_baselines baseline
SET baseline.latest_measurement_at = (
    SELECT MAX(reading.measured_at)
    FROM collar_telemetry_readings reading
    JOIN collar_animal_assignments assignment
        ON assignment.assignment_id = reading.assignment_id
    WHERE assignment.farm_id = baseline.farm_id
        AND assignment.animal_id = baseline.animal_id
        AND reading.data_origin = 'PHYSICAL'
        AND reading.measured_at >= baseline.window_start
        AND reading.measured_at <= baseline.window_end
);

ALTER TABLE herd_guardian_alerts
    ADD COLUMN detection_category VARCHAR(40) NULL AFTER detection_id,
    ADD COLUMN active_category VARCHAR(40) NULL AFTER detection_category;

UPDATE herd_guardian_alerts alert
JOIN herd_guardian_detections detection
    ON detection.detection_id = alert.detection_id
SET alert.detection_category = detection.category;

UPDATE herd_guardian_alerts duplicate_alert
JOIN (
    SELECT farm_id, animal_id, detection_category, MIN(alert_id) AS canonical_alert_id
    FROM herd_guardian_alerts
    WHERE state IN ('ACTIVE', 'ACKNOWLEDGED')
    GROUP BY farm_id, animal_id, detection_category
    HAVING COUNT(*) > 1
) active_duplicates
    ON active_duplicates.farm_id = duplicate_alert.farm_id
    AND active_duplicates.animal_id = duplicate_alert.animal_id
    AND active_duplicates.detection_category = duplicate_alert.detection_category
SET duplicate_alert.state = 'RESOLVED',
    duplicate_alert.resolved_at = GREATEST(UTC_TIMESTAMP(6), duplicate_alert.created_at)
WHERE duplicate_alert.alert_id <> active_duplicates.canonical_alert_id;

UPDATE herd_guardian_alerts
SET active_category = CASE
    WHEN state IN ('ACTIVE', 'ACKNOWLEDGED') THEN detection_category
    ELSE NULL
END;

ALTER TABLE herd_guardian_alerts
    MODIFY COLUMN detection_category VARCHAR(40) NOT NULL,
    ADD UNIQUE KEY uq_hg_active_alert_category (farm_id, animal_id, active_category),
    ADD CONSTRAINT chk_hg_active_alert_category_state CHECK (
        (state IN ('ACTIVE', 'ACKNOWLEDGED') AND active_category = detection_category)
        OR (state = 'RESOLVED' AND active_category IS NULL)
    );

ALTER TABLE herd_guardian_detections
    ADD COLUMN alert_id BIGINT NULL AFTER reading_id;

UPDATE herd_guardian_detections detection
JOIN herd_guardian_alerts alert
    ON alert.detection_id = detection.detection_id
SET detection.alert_id = alert.alert_id;

ALTER TABLE herd_guardian_detections
    ADD KEY idx_hg_detection_alert_evidence (alert_id, farm_id, measured_at, detection_id),
    ADD CONSTRAINT fk_hg_detection_alert
        FOREIGN KEY (alert_id) REFERENCES herd_guardian_alerts (alert_id)
        ON DELETE RESTRICT;
