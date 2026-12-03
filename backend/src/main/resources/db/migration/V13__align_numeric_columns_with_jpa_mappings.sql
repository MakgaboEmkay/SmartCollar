ALTER TABLE auth_otp_challenges
    MODIFY COLUMN attempt_count INT NOT NULL DEFAULT 0;

ALTER TABLE herd_guardian_baseline_metrics
    MODIFY COLUMN hour_of_day_utc SMALLINT NOT NULL DEFAULT 24;
