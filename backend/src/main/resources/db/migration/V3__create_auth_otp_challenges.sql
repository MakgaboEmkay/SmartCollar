CREATE TABLE auth_otp_challenges (
    challenge_id CHAR(36) NOT NULL,
    user_id BIGINT NOT NULL,
    purpose VARCHAR(24) NOT NULL,
    otp_hash BINARY(32) NOT NULL,
    attempt_count TINYINT UNSIGNED NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    last_sent_at TIMESTAMP(6) NOT NULL,
    expires_at TIMESTAMP(6) NOT NULL,
    verified_at TIMESTAMP(6) NULL,
    invalidated_at TIMESTAMP(6) NULL,
    reset_token_hash BINARY(32) NULL,
    reset_token_expires_at TIMESTAMP(6) NULL,
    PRIMARY KEY (challenge_id),
    UNIQUE KEY uq_auth_otp_reset_token_hash (reset_token_hash),
    KEY idx_auth_otp_user_purpose_state (user_id, purpose, invalidated_at, expires_at),
    CONSTRAINT fk_auth_otp_challenge_user
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_auth_otp_purpose
        CHECK (purpose IN ('LOGIN', 'PASSWORD_RESET')),
    CONSTRAINT chk_auth_otp_attempt_count
        CHECK (attempt_count BETWEEN 0 AND 5),
    CONSTRAINT chk_auth_otp_expiry
        CHECK (expires_at > created_at),
    CONSTRAINT chk_auth_otp_reset_expiry
        CHECK (reset_token_expires_at IS NULL OR reset_token_hash IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE auth_otp_rate_limits (
    scope_hash CHAR(64) NOT NULL,
    window_started_at TIMESTAMP(6) NOT NULL,
    request_count INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (scope_hash),
    KEY idx_auth_otp_rate_window (window_started_at),
    CONSTRAINT chk_auth_otp_rate_count CHECK (request_count >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
