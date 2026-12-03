ALTER TABLE herd_guardian_detections
    ADD UNIQUE KEY uq_hg_detection_context (detection_id, farm_id, animal_id);

ALTER TABLE herd_guardian_alerts
    ADD UNIQUE KEY uq_hg_alert_context (alert_id, farm_id, animal_id);

CREATE TABLE animal_health_profiles (
    profile_id BIGINT NOT NULL AUTO_INCREMENT,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    health_status VARCHAR(32) NOT NULL DEFAULT 'NOT_RECORDED',
    health_notes TEXT NULL,
    known_allergies TEXT NULL,
    health_considerations TEXT NULL,
    last_reviewed_at TIMESTAMP(6) NULL,
    next_review_at TIMESTAMP(6) NULL,
    updated_by BIGINT NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (profile_id),
    UNIQUE KEY uq_animal_health_profile_animal (animal_id, farm_id),
    KEY idx_animal_health_profile_review (farm_id, next_review_at),
    CONSTRAINT fk_animal_health_profile_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_animal_health_profile_updated_by
        FOREIGN KEY (updated_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_animal_health_profile_status
        CHECK (health_status IN ('NOT_RECORDED', 'REQUIRES_REVIEW', 'UNDER_CARE', 'STABLE')),
    CONSTRAINT chk_animal_health_profile_review_dates
        CHECK (next_review_at IS NULL OR last_reviewed_at IS NULL
            OR next_review_at >= last_reviewed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE health_records (
    record_id BIGINT NOT NULL AUTO_INCREMENT,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    record_type VARCHAR(24) NOT NULL,
    title VARCHAR(180) NOT NULL,
    summary TEXT NULL,
    occurred_at TIMESTAMP(6) NOT NULL,
    created_by BIGINT NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (record_id),
    UNIQUE KEY uq_health_record_context (record_id, farm_id, animal_id),
    KEY idx_health_record_farm_animal_time (farm_id, animal_id, occurred_at, record_id),
    KEY idx_health_record_type_time (farm_id, animal_id, record_type, occurred_at),
    CONSTRAINT fk_health_record_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_health_record_created_by
        FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_health_record_type
        CHECK (record_type IN ('NOTE', 'VACCINATION', 'TREATMENT', 'VETERINARY_VISIT'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE vaccination_records (
    record_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    vaccination_name VARCHAR(160) NOT NULL,
    vaccination_type VARCHAR(80) NULL,
    administered_on DATE NOT NULL,
    next_due_on DATE NULL,
    product_details TEXT NULL,
    administered_by VARCHAR(160) NULL,
    notes TEXT NULL,
    supporting_reference VARCHAR(255) NULL,
    PRIMARY KEY (record_id),
    KEY idx_vaccination_farm_animal_due (farm_id, animal_id, next_due_on),
    CONSTRAINT fk_vaccination_health_record
        FOREIGN KEY (record_id, farm_id, animal_id)
        REFERENCES health_records (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_vaccination_due_date
        CHECK (next_due_on IS NULL OR next_due_on >= administered_on)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE treatment_records (
    record_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    treatment_reason TEXT NOT NULL,
    treatment_description TEXT NOT NULL,
    medication_name VARCHAR(160) NULL,
    dosage VARCHAR(120) NULL,
    administration_route VARCHAR(80) NULL,
    frequency VARCHAR(120) NULL,
    started_on DATE NOT NULL,
    ended_on DATE NULL,
    outcome VARCHAR(80) NULL,
    notes TEXT NULL,
    administered_by VARCHAR(160) NULL,
    updated_by BIGINT NOT NULL,
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (record_id),
    UNIQUE KEY uq_treatment_record_context (record_id, farm_id, animal_id),
    KEY idx_treatment_farm_animal_started (farm_id, animal_id, started_on, record_id),
    CONSTRAINT fk_treatment_health_record
        FOREIGN KEY (record_id, farm_id, animal_id)
        REFERENCES health_records (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_treatment_updated_by
        FOREIGN KEY (updated_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_treatment_date_range
        CHECK (ended_on IS NULL OR ended_on >= started_on)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE health_treatment_revisions (
    revision_id BIGINT NOT NULL AUTO_INCREMENT,
    treatment_record_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    revision_number INT NOT NULL,
    previous_values_json LONGTEXT NOT NULL,
    changed_by BIGINT NOT NULL,
    changed_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (revision_id),
    UNIQUE KEY uq_treatment_revision_number (treatment_record_id, revision_number),
    KEY idx_treatment_revision_history (farm_id, animal_id, treatment_record_id, revision_number),
    CONSTRAINT fk_treatment_revision_treatment
        FOREIGN KEY (treatment_record_id, farm_id, animal_id)
        REFERENCES treatment_records (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_treatment_revision_changed_by
        FOREIGN KEY (changed_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_treatment_revision_number CHECK (revision_number > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE veterinary_visits (
    record_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    veterinarian_name VARCHAR(160) NULL,
    practice_name VARCHAR(160) NULL,
    visit_reason TEXT NOT NULL,
    clinical_notes TEXT NULL,
    findings TEXT NULL,
    recommendations TEXT NULL,
    visited_on DATE NOT NULL,
    follow_up_on DATE NULL,
    PRIMARY KEY (record_id),
    UNIQUE KEY uq_veterinary_visit_context (record_id, farm_id, animal_id),
    KEY idx_veterinary_visit_farm_animal_followup (farm_id, animal_id, follow_up_on),
    CONSTRAINT fk_veterinary_visit_health_record
        FOREIGN KEY (record_id, farm_id, animal_id)
        REFERENCES health_records (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_veterinary_visit_follow_up
        CHECK (follow_up_on IS NULL OR follow_up_on >= visited_on)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE veterinary_visit_related_records (
    related_link_id BIGINT NOT NULL AUTO_INCREMENT,
    visit_record_id BIGINT NOT NULL,
    related_record_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    linked_by BIGINT NOT NULL,
    linked_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (related_link_id),
    UNIQUE KEY uq_vet_visit_related (visit_record_id, related_record_id),
    KEY idx_veterinary_visit_related_record (farm_id, animal_id, related_record_id),
    CONSTRAINT fk_vet_visit_related_visit
        FOREIGN KEY (visit_record_id, farm_id, animal_id)
        REFERENCES veterinary_visits (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_vet_visit_related_record
        FOREIGN KEY (related_record_id, farm_id, animal_id)
        REFERENCES health_records (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_vet_visit_related_linked_by
        FOREIGN KEY (linked_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_vet_visit_not_related_to_self CHECK (visit_record_id <> related_record_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE health_reminders (
    reminder_id BIGINT NOT NULL AUTO_INCREMENT,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    related_record_id BIGINT NULL,
    reminder_type VARCHAR(32) NOT NULL,
    title VARCHAR(180) NOT NULL,
    details TEXT NULL,
    due_at TIMESTAMP(6) NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    completed_at TIMESTAMP(6) NULL,
    created_by BIGINT NOT NULL,
    updated_by BIGINT NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (reminder_id),
    KEY idx_health_reminder_due (farm_id, status, due_at, reminder_id),
    KEY idx_health_reminder_animal (farm_id, animal_id, due_at, reminder_id),
    CONSTRAINT fk_health_reminder_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_health_reminder_related_record
        FOREIGN KEY (related_record_id, farm_id, animal_id)
        REFERENCES health_records (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_health_reminder_created_by
        FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT fk_health_reminder_updated_by
        FOREIGN KEY (updated_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_health_reminder_type
        CHECK (reminder_type IN ('VACCINATION', 'MEDICATION', 'TREATMENT_FOLLOW_UP',
            'VETERINARY_APPOINTMENT', 'HEALTH_REVIEW')),
    CONSTRAINT chk_health_reminder_status
        CHECK (status IN ('PENDING', 'COMPLETED', 'CANCELLED')),
    CONSTRAINT chk_health_reminder_completion
        CHECK ((status = 'COMPLETED' AND completed_at IS NOT NULL)
            OR (status <> 'COMPLETED' AND completed_at IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE health_record_alert_links (
    link_id BIGINT NOT NULL AUTO_INCREMENT,
    health_record_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NOT NULL,
    alert_id BIGINT NULL,
    detection_id BIGINT NULL,
    linked_by BIGINT NOT NULL,
    linked_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (link_id),
    UNIQUE KEY uq_health_record_alert_link (health_record_id, alert_id),
    UNIQUE KEY uq_health_record_detection_link (health_record_id, detection_id),
    KEY idx_health_record_alert_links_animal (farm_id, animal_id, linked_at),
    CONSTRAINT fk_health_record_alert_link_record
        FOREIGN KEY (health_record_id, farm_id, animal_id)
        REFERENCES health_records (record_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_health_record_alert_link_alert
        FOREIGN KEY (alert_id, farm_id, animal_id)
        REFERENCES herd_guardian_alerts (alert_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_health_record_alert_link_detection
        FOREIGN KEY (detection_id, farm_id, animal_id)
        REFERENCES herd_guardian_detections (detection_id, farm_id, animal_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_health_record_alert_link_user
        FOREIGN KEY (linked_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_health_record_alert_link_target
        CHECK (alert_id IS NOT NULL OR detection_id IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
