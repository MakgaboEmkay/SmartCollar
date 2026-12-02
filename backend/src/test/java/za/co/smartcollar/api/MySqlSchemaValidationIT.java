package za.co.smartcollar.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.core.env.MapPropertySource;

class MySqlSchemaValidationIT {

	private static final String VALIDATION_SCHEMA = "smartcollar_smart_response_validation_20261202";
	private static final String SERVER_URL = "jdbc:mysql://localhost:3306/"
			+ "?useSSL=false&allowPublicKeyRetrieval=true&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true";

	@Test
	void migratesFreshV1ToV9SchemaAndValidatesHibernateMappings() throws Exception {
		assumeTrue("true".equals(System.getProperty("smartcollar.mysql-validation")));
		String username = System.getenv("DB_USERNAME");
		String password = System.getenv("DB_PASSWORD");
		assumeTrue(username != null && !username.isBlank() && password != null && !password.isBlank());

		boolean createdByThisTest = false;
		try (Connection serverConnection = DriverManager.getConnection(SERVER_URL, username, password)) {
			assertThat(schemaExists(serverConnection, VALIDATION_SCHEMA))
					.as("dedicated validation schema must not exist before this test")
					.isFalse();

			try (Statement statement = serverConnection.createStatement();
					ResultSet versionResult = statement.executeQuery("SELECT VERSION()")) {
				assertThat(versionResult.next()).isTrue();
				assertThat(versionResult.getString(1)).startsWith("8.4.11");
			}

			try (Statement statement = serverConnection.createStatement()) {
				statement.execute(
						"CREATE DATABASE `" + VALIDATION_SCHEMA
								+ "` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci");
				createdByThisTest = true;
			}

			try {
				String schemaUrl = SERVER_URL.replace(
						"jdbc:mysql://localhost:3306/",
						"jdbc:mysql://localhost:3306/" + VALIDATION_SCHEMA);
				Flyway flyway = Flyway.configure()
						.dataSource(schemaUrl, username, password)
						.locations("classpath:db/migration")
						.schemas(VALIDATION_SCHEMA)
						.defaultSchema(VALIDATION_SCHEMA)
						.cleanDisabled(true)
						.load();
				assertThat(flyway.migrate().migrationsExecuted).isEqualTo(9);
				flyway.validate();
				assertV9Schema(serverConnection);

				Map<String, Object> applicationProperties = new HashMap<>();
				applicationProperties.put("spring.datasource.url", schemaUrl);
				applicationProperties.put("spring.datasource.username", username);
				applicationProperties.put("spring.datasource.password", password);
				applicationProperties.put("spring.datasource.driver-class-name", "com.mysql.cj.jdbc.Driver");
				applicationProperties.put("spring.jpa.hibernate.ddl-auto", "validate");
				applicationProperties.put("spring.jpa.properties.hibernate.dialect", "org.hibernate.dialect.MySQLDialect");
				applicationProperties.put("spring.jpa.properties.hibernate.jdbc.time_zone", "UTC");
				applicationProperties.put("spring.flyway.enabled", "false");
				applicationProperties.put("spring.sql.init.mode", "never");
				applicationProperties.put("spring.main.banner-mode", "off");
				applicationProperties.put("smartcollar.security.jwt.secret",
						"phase-four-schema-validation-only-secret-key-0123456789");
				applicationProperties.put("smartcollar.security.jwt.issuer", "schema-validation");
				applicationProperties.put("smartcollar.auth.otp.pepper",
						"phase-four-schema-validation-only-otp-pepper");

				try (ConfigurableApplicationContext context = new SpringApplicationBuilder(
						SmartcollarApiApplication.class)
						.web(WebApplicationType.NONE)
						.initializers(applicationContext -> applicationContext.getEnvironment().getPropertySources().addFirst(
								new MapPropertySource("mysqlValidation", applicationProperties)))
						.run()) {
					assertThat(context.isActive()).isTrue();
				}
			} finally {
				if (createdByThisTest) {
					try (Statement statement = serverConnection.createStatement()) {
						statement.execute("DROP DATABASE `" + VALIDATION_SCHEMA + "`");
					}
					assertThat(schemaExists(serverConnection, VALIDATION_SCHEMA))
							.as("the temporary validation schema must be removed")
							.isFalse();
				}
			}
		}
	}

	private void assertV9Schema(Connection connection) throws Exception {
		assertThat(tableExists(connection, "herd_guardian_ml_assessments")).isTrue();
		assertThat(columnIsNullable(connection, "herd_guardian_detections", "ml_assessment_id"))
				.as("existing detections remain valid without ML assessment references")
				.isTrue();

		assertIndex(connection, "herd_guardian_ml_assessments", "uq_hg_ml_assessment_reading",
				true, "reading_id");
		assertIndex(connection, "herd_guardian_ml_assessments", "idx_hg_ml_assessment_farm_animal_time",
				false, "farm_id", "animal_id", "measured_at");
		assertIndex(connection, "herd_guardian_detections", "uq_hg_detection_ml_assessment",
				true, "ml_assessment_id");

		assertForeignKey(connection, "herd_guardian_ml_assessments", "fk_hg_ml_assessment_reading",
				"reading_id:collar_telemetry_readings.reading_id:RESTRICT");
		assertForeignKey(connection, "herd_guardian_ml_assessments", "fk_hg_ml_assessment_animal_farm",
				"animal_id:animals.id:RESTRICT", "farm_id:animals.farm_id:RESTRICT");
		assertForeignKey(connection, "herd_guardian_ml_assessments", "fk_hg_ml_assessment_collar_farm",
				"collar_id:collars.id:RESTRICT", "farm_id:collars.farm_id:RESTRICT");
		assertForeignKey(connection, "herd_guardian_detections", "fk_hg_detection_ml_assessment",
				"ml_assessment_id:herd_guardian_ml_assessments.assessment_id:RESTRICT");

		assertCheckConstraint(connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_status");
		assertCheckConstraint(connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_origin");
		assertCheckConstraint(
				connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_training_origin");
		assertCheckConstraint(connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_score");
		assertCheckConstraint(
				connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_probability");
	}

	private boolean tableExists(Connection connection, String tableName) throws Exception {
		try (PreparedStatement statement = connection.prepareStatement(
				"SELECT COUNT(*) FROM information_schema.tables "
						+ "WHERE table_schema = ? AND table_name = ?")) {
			statement.setString(1, VALIDATION_SCHEMA);
			statement.setString(2, tableName);
			try (ResultSet result = statement.executeQuery()) {
				result.next();
				return result.getInt(1) == 1;
			}
		}
	}

	private boolean columnIsNullable(Connection connection, String tableName, String columnName)
			throws Exception {
		try (PreparedStatement statement = connection.prepareStatement(
				"SELECT is_nullable FROM information_schema.columns "
						+ "WHERE table_schema = ? AND table_name = ? AND column_name = ?")) {
			statement.setString(1, VALIDATION_SCHEMA);
			statement.setString(2, tableName);
			statement.setString(3, columnName);
			try (ResultSet result = statement.executeQuery()) {
				assertThat(result.next()).isTrue();
				return "YES".equalsIgnoreCase(result.getString(1));
			}
		}
	}

	private void assertIndex(
			Connection connection,
			String tableName,
			String indexName,
			boolean unique,
			String... expectedColumns) throws Exception {
		List<String> columns = new ArrayList<>();
		try (PreparedStatement statement = connection.prepareStatement(
				"SELECT column_name, non_unique FROM information_schema.statistics "
						+ "WHERE table_schema = ? AND table_name = ? AND index_name = ? "
						+ "ORDER BY seq_in_index")) {
			statement.setString(1, VALIDATION_SCHEMA);
			statement.setString(2, tableName);
			statement.setString(3, indexName);
			try (ResultSet result = statement.executeQuery()) {
				while (result.next()) {
					columns.add(result.getString("column_name"));
					assertThat(result.getInt("non_unique")).isEqualTo(unique ? 0 : 1);
				}
			}
		}
		assertThat(columns).as("index %s on %s", indexName, tableName)
				.containsExactly(expectedColumns);
	}

	private void assertForeignKey(
			Connection connection,
			String tableName,
			String constraintName,
			String... expectedReferences) throws Exception {
		List<String> references = new ArrayList<>();
		try (PreparedStatement statement = connection.prepareStatement("""
				SELECT kcu.column_name, kcu.referenced_table_name, kcu.referenced_column_name,
					rc.delete_rule
				FROM information_schema.key_column_usage kcu
				JOIN information_schema.referential_constraints rc
					ON rc.constraint_schema = kcu.constraint_schema
					AND rc.table_name = kcu.table_name
					AND rc.constraint_name = kcu.constraint_name
				WHERE kcu.constraint_schema = ? AND kcu.table_name = ?
					AND kcu.constraint_name = ? AND kcu.referenced_table_name IS NOT NULL
				ORDER BY kcu.ordinal_position
				""")) {
			statement.setString(1, VALIDATION_SCHEMA);
			statement.setString(2, tableName);
			statement.setString(3, constraintName);
			try (ResultSet result = statement.executeQuery()) {
				while (result.next()) {
					references.add(result.getString("column_name") + ":"
							+ result.getString("referenced_table_name") + "."
							+ result.getString("referenced_column_name") + ":"
							+ result.getString("delete_rule"));
				}
			}
		}
		assertThat(references).as("foreign key %s on %s", constraintName, tableName)
				.containsExactly(expectedReferences);
	}

	private void assertCheckConstraint(Connection connection, String tableName, String constraintName)
			throws Exception {
		try (PreparedStatement statement = connection.prepareStatement(
				"SELECT constraint_type FROM information_schema.table_constraints "
						+ "WHERE constraint_schema = ? AND table_name = ? AND constraint_name = ?")) {
			statement.setString(1, VALIDATION_SCHEMA);
			statement.setString(2, tableName);
			statement.setString(3, constraintName);
			try (ResultSet result = statement.executeQuery()) {
				assertThat(result.next()).as("check constraint %s", constraintName).isTrue();
				assertThat(result.getString("constraint_type")).isEqualTo("CHECK");
			}
		}
	}

	private boolean schemaExists(Connection connection, String schemaName) throws Exception {
		try (PreparedStatement statement = connection.prepareStatement(
				"SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = ?")) {
			statement.setString(1, schemaName);
			try (ResultSet result = statement.executeQuery()) {
				result.next();
				return result.getInt(1) > 0;
			}
		}
	}
}
