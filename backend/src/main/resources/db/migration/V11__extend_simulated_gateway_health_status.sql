ALTER TABLE simulated_gateway_health
    ADD COLUMN oldest_pending_at TIMESTAMP(6) NULL,
    ADD COLUMN last_successful_sync_at TIMESTAMP(6) NULL;
