package za.co.smartcollar.api;

import static org.junit.jupiter.api.Assertions.assertThrows;

import java.sql.PreparedStatement;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_telemetry_schema_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@Transactional
class TelemetrySchemaIntegrationTest {

	@Autowired
	private JdbcTemplate jdbcTemplate;

	@Test
	void enforcesCollarFarmAssignmentAndReadingConstraints() {
		String suffix = UUID.randomUUID().toString();
		long firstFarmId = createFarm("First " + suffix);
		long secondFarmId = createFarm("Second " + suffix);
		long firstAnimalId = createAnimal(firstFarmId, "First animal " + suffix);
		long secondAnimalId = createAnimal(secondFarmId, "Second animal " + suffix);
		long firstCollarId = createCollar(firstFarmId);
		long secondCollarId = createCollar(secondFarmId);

		long assignmentId = createAssignment(firstCollarId, firstFarmId, firstAnimalId);
		String eventUuid = UUID.randomUUID().toString();
		createReading(eventUuid, firstCollarId, firstFarmId, assignmentId);

		assertThrows(DataIntegrityViolationException.class,
				() -> createReading(eventUuid, firstCollarId, firstFarmId, assignmentId));
		assertThrows(DataIntegrityViolationException.class,
				() -> createReading(UUID.randomUUID().toString(), firstCollarId, secondFarmId, null));
		assertThrows(DataIntegrityViolationException.class,
				() -> createReading(UUID.randomUUID().toString(), secondCollarId, secondFarmId, assignmentId));

		assertThrows(DataIntegrityViolationException.class,
				() -> createAssignment(firstCollarId, firstFarmId, secondAnimalId));
		assertThrows(DataIntegrityViolationException.class,
				() -> jdbcTemplate.update(
						"INSERT INTO collar_animal_assignments "
								+ "(collar_id, farm_id, animal_id, started_at, ended_at) VALUES (?, ?, ?, ?, ?)",
						firstCollarId,
						firstFarmId,
						firstAnimalId,
						Timestamp.from(Instant.parse("2026-01-02T00:00:00Z")),
						Timestamp.from(Instant.parse("2026-01-01T00:00:00Z"))));
	}

	@Test
	void enforcesCredentialFarmBindingAndTelemetryRanges() {
		String suffix = UUID.randomUUID().toString();
		long firstFarmId = createFarm("Credential farm " + suffix);
		long secondFarmId = createFarm("Other farm " + suffix);
		long collarId = createCollar(firstFarmId);

		assertThrows(DataIntegrityViolationException.class,
				() -> jdbcTemplate.update(
						"INSERT INTO device_credentials "
								+ "(credential_id, collar_id, farm_id, credential_hash) VALUES (?, ?, ?, ?)",
						UUID.randomUUID().toString(),
						collarId,
						secondFarmId,
						new byte[32]));

		assertThrows(DataIntegrityViolationException.class,
				() -> jdbcTemplate.update(
						"INSERT INTO collar_telemetry_readings "
								+ "(event_uuid, collar_id, farm_id, data_origin, measured_at, gps_latitude, gps_longitude) "
								+ "VALUES (?, ?, ?, ?, ?, ?, ?)",
						UUID.randomUUID().toString(),
						collarId,
						firstFarmId,
						"PHYSICAL",
						Timestamp.from(Instant.parse("2026-01-01T00:00:00Z")),
						91.0,
						20.0));
	}

	private long createFarm(String name) {
		return insertAndReturnId("id", "INSERT INTO farms (name) VALUES (?)", name);
	}

	private long createAnimal(long farmId, String name) {
		return insertAndReturnId(
				"id",
				"INSERT INTO animals (farm_id, name, species) VALUES (?, ?, ?)",
				farmId,
				name,
				"CATTLE");
	}

	private long createCollar(long farmId) {
		return insertAndReturnId(
				"id",
				"INSERT INTO collars (farm_id, collar_type) VALUES (?, ?)",
				farmId,
				"PHYSICAL");
	}

	private long createAssignment(long collarId, long farmId, long animalId) {
		return insertAndReturnId(
				"assignment_id",
				"INSERT INTO collar_animal_assignments (collar_id, farm_id, animal_id, started_at) "
						+ "VALUES (?, ?, ?, ?)",
				collarId,
				farmId,
				animalId,
				Timestamp.from(Instant.parse("2026-01-01T00:00:00Z")));
	}

	private void createReading(String eventUuid, long collarId, long farmId, Long assignmentId) {
		jdbcTemplate.update(
				"INSERT INTO collar_telemetry_readings "
						+ "(event_uuid, collar_id, farm_id, assignment_id, data_origin, measured_at, esp32_status) "
						+ "VALUES (?, ?, ?, ?, ?, ?, ?)",
				eventUuid,
				collarId,
				farmId,
				assignmentId,
				"PHYSICAL",
				Timestamp.from(Instant.parse("2026-01-01T00:01:00Z")),
				"OK");
	}

	private long insertAndReturnId(String generatedColumn, String sql, Object... values) {
		KeyHolder keyHolder = new GeneratedKeyHolder();
		jdbcTemplate.update(connection -> {
			PreparedStatement statement = connection.prepareStatement(sql, new String[] { generatedColumn });
			for (int index = 0; index < values.length; index++) {
				statement.setObject(index + 1, values[index]);
			}
			return statement;
		}, keyHolder);
		Number key = keyHolder.getKey();
		if (key == null) {
			throw new IllegalStateException("Database did not return a generated key");
		}
		return key.longValue();
	}
}
