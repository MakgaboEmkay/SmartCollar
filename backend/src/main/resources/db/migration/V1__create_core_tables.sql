CREATE TABLE users (
    id BIGINT NOT NULL AUTO_INCREMENT,
    email VARCHAR(254) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(150) NOT NULL,
    phone_number VARCHAR(32) NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT uq_users_email UNIQUE (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE farms (
    id BIGINT NOT NULL AUTO_INCREMENT,
    name VARCHAR(150) NOT NULL,
    description VARCHAR(500) NULL,
    address_line VARCHAR(255) NULL,
    locality VARCHAR(120) NULL,
    region VARCHAR(120) NULL,
    country VARCHAR(120) NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_farms_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE farm_members (
    farm_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    role VARCHAR(32) NOT NULL DEFAULT 'STAFF',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (farm_id, user_id),
    KEY idx_farm_members_user_id (user_id),
    CONSTRAINT fk_farm_members_farm
        FOREIGN KEY (farm_id) REFERENCES farms (id)
        ON DELETE CASCADE,
    CONSTRAINT fk_farm_members_user
        FOREIGN KEY (user_id) REFERENCES users (id)
        ON DELETE CASCADE,
    CONSTRAINT chk_farm_members_role
        CHECK (role IN ('OWNER', 'ADMIN', 'STAFF', 'VIEWER'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE animals (
    id BIGINT NOT NULL AUTO_INCREMENT,
    farm_id BIGINT NOT NULL,
    name VARCHAR(120) NOT NULL,
    tag_identifier VARCHAR(100) NULL,
    species VARCHAR(80) NOT NULL,
    breed VARCHAR(120) NULL,
    sex VARCHAR(16) NULL,
    date_of_birth DATE NULL,
    notes TEXT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_animals_farm_tag_identifier (farm_id, tag_identifier),
    UNIQUE KEY uq_animals_id_farm_id (id, farm_id),
    KEY idx_animals_farm_name (farm_id, name),
    CONSTRAINT fk_animals_farm
        FOREIGN KEY (farm_id) REFERENCES farms (id)
        ON DELETE CASCADE,
    CONSTRAINT chk_animals_sex
        CHECK (sex IS NULL OR sex IN ('FEMALE', 'MALE', 'UNKNOWN'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE collars (
    id BIGINT NOT NULL AUTO_INCREMENT,
    farm_id BIGINT NOT NULL,
    animal_id BIGINT NULL,
    collar_type VARCHAR(16) NOT NULL DEFAULT 'SIMULATED',
    device_identifier VARCHAR(128) NULL,
    name VARCHAR(120) NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    last_seen_at TIMESTAMP NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_collars_device_identifier (device_identifier),
    UNIQUE KEY uq_collars_id_farm_id (id, farm_id),
    KEY idx_collars_farm_animal (farm_id, animal_id),
    CONSTRAINT fk_collars_farm
        FOREIGN KEY (farm_id) REFERENCES farms (id)
        ON DELETE CASCADE,
    CONSTRAINT fk_collars_animal_farm
        FOREIGN KEY (animal_id, farm_id) REFERENCES animals (id, farm_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_collars_type
        CHECK (collar_type IN ('SIMULATED', 'PHYSICAL'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE sensors (
    id BIGINT NOT NULL AUTO_INCREMENT,
    farm_id BIGINT NOT NULL,
    collar_id BIGINT NOT NULL,
    sensor_key VARCHAR(64) NOT NULL,
    sensor_type VARCHAR(64) NOT NULL,
    unit VARCHAR(32) NULL,
    is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_sensors_collar_sensor_key (collar_id, sensor_key),
    KEY idx_sensors_farm_collar (farm_id, collar_id),
    CONSTRAINT fk_sensors_collar_farm
        FOREIGN KEY (collar_id, farm_id) REFERENCES collars (id, farm_id)
        ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
