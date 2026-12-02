CREATE TABLE simulated_gateway_health (
    collar_id BIGINT NOT NULL,
    farm_id BIGINT NOT NULL,
    last_reported_at TIMESTAMP(6) NOT NULL,
    queued_telemetry_count INT NOT NULL,
    rejected_telemetry_count INT NOT NULL,
    PRIMARY KEY (collar_id),
    KEY idx_sim_gateway_health_farm_reported (farm_id, last_reported_at),
    CONSTRAINT fk_sim_gateway_health_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_sim_gateway_queued_count
        CHECK (queued_telemetry_count BETWEEN 0 AND 1000000),
    CONSTRAINT chk_sim_gateway_rejected_count
        CHECK (rejected_telemetry_count BETWEEN 0 AND queued_telemetry_count)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
