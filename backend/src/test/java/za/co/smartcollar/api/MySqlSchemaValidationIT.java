package za.co.smartcollar.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Test;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.web.server.servlet.context.ServletWebServerApplicationContext;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.core.env.MapPropertySource;

class MySqlSchemaValidationIT {

	private static final String VALIDATION_SCHEMA = "smartcollar_smart_response_validation_20261202";
	private static final String SERVER_URL = "jdbc:mysql://localhost:3306/"
			+ "?useSSL=false&allowPublicKeyRetrieval=true&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true";

	@Test
	void migratesFreshV1ToV14SchemaAndValidatesHibernateMappings() throws Exception {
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
				Flyway flywayToV12 = Flyway.configure()
						.dataSource(schemaUrl, username, password)
						.locations("classpath:db/migration")
						.schemas(VALIDATION_SCHEMA)
						.defaultSchema(VALIDATION_SCHEMA)
						.cleanDisabled(true)
						.target(MigrationVersion.fromVersion("12"))
						.load();
				assertThat(flywayToV12.migrate().migrationsExecuted).isEqualTo(12);

				String otpChallengeId = seedOtpChallengeAtAttemptLimit(schemaUrl, username, password);
				Flyway flyway = Flyway.configure()
						.dataSource(schemaUrl, username, password)
						.locations("classpath:db/migration")
						.schemas(VALIDATION_SCHEMA)
						.defaultSchema(VALIDATION_SCHEMA)
						.cleanDisabled(true)
						.load();
				assertThat(flyway.migrate().migrationsExecuted).isEqualTo(2);
				flyway.validate();
				assertV13Schema(serverConnection);
				assertV14Schema(serverConnection);
				assertOtpAttemptCount(schemaUrl, username, password, otpChallengeId, 5);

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
				applicationProperties.put("server.port", "0");
				applicationProperties.put("smartcollar.security.jwt.secret",
						"phase-four-schema-validation-only-secret-key-0123456789");
				applicationProperties.put("smartcollar.security.jwt.issuer", "schema-validation");
				applicationProperties.put("smartcollar.auth.otp.pepper",
						"phase-four-schema-validation-only-otp-pepper");

				try (ConfigurableApplicationContext context = new SpringApplicationBuilder(
						SmartcollarApiApplication.class)
						.web(WebApplicationType.SERVLET)
						.initializers(applicationContext -> applicationContext.getEnvironment().getPropertySources().addFirst(
								new MapPropertySource("mysqlValidation", applicationProperties)))
						.run()) {
					assertThat(context.isActive()).isTrue();
					assertThat(context).isInstanceOf(ServletWebServerApplicationContext.class);
					assertThat(((ServletWebServerApplicationContext) context)
							.getWebServer().getPort()).isPositive();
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

	private void assertV13Schema(Connection connection) throws Exception {
		assertThat(columnDataType(connection, "auth_otp_challenges", "attempt_count"))
				.as("OTP attempt_count must match the JPA int mapping")
				.isEqualTo("int");
		assertThat(columnIsNullable(connection, "auth_otp_challenges", "attempt_count")).isFalse();
		assertThat(columnDefault(connection, "auth_otp_challenges", "attempt_count")).isEqualTo("0");
		assertCheckConstraint(connection, "auth_otp_challenges", "chk_auth_otp_attempt_count");

		assertThat(columnDataType(connection, "herd_guardian_baseline_metrics", "hour_of_day_utc"))
				.as("baseline hour_of_day_utc must match the JPA short mapping")
				.isEqualTo("smallint");
		assertThat(columnIsNullable(connection, "herd_guardian_baseline_metrics", "hour_of_day_utc"))
				.isFalse();
		assertThat(columnDefault(connection, "herd_guardian_baseline_metrics", "hour_of_day_utc"))
				.isEqualTo("24");
		assertCheckConstraint(
				connection, "herd_guardian_baseline_metrics", "chk_hg_baseline_metric_hour");

		assertThat(tableExists(connection, "herd_guardian_ml_assessments")).isTrue();
		assertThat(columnIsNullable(connection, "herd_guardian_detections", "ml_assessment_id"))
				.as("existing detections remain valid without ML assessment references")
				.isTrue();
		for (String table : List.of(
				"animal_health_profiles",
				"health_records",
				"vaccination_records",
				"treatment_records",
				"health_treatment_revisions",
				"veterinary_visits",
				"veterinary_visit_related_records",
				"health_reminders",
				"health_record_alert_links")) {
			assertThat(tableExists(connection, table)).as("required table %s", table).isTrue();
		}

		assertThat(columnIsNullable(connection, "simulated_gateway_health", "oldest_pending_at"))
				.as("V11 oldest pending time is optional for older clients")
				.isTrue();
		assertThat(columnIsNullable(connection, "simulated_gateway_health", "last_successful_sync_at"))
				.as("V11 last successful sync time is optional for older clients")
				.isTrue();
		for (String table : List.of(
				"simulated_gateways",
				"simulated_gateway_collar_assignments",
				"simulated_gateway_rejected_readings",
				"simulated_gateway_retry_commands",
				"simulated_gateway_local_events")) {
			assertThat(tableExists(connection, table)).as("required table %s", table).isTrue();
		}
		assertThat(columnIsNullable(connection, "simulated_gateway_health", "gateway_id"))
				.as("existing simulator health reports remain compatible without a gateway")
				.isTrue();

		assertIndex(connection, "herd_guardian_ml_assessments", "uq_hg_ml_assessment_reading",
				true, "reading_id");
		assertIndex(connection, "herd_guardian_ml_assessments", "idx_hg_ml_assessment_farm_animal_time",
				false, "farm_id", "animal_id", "measured_at");
		assertIndex(connection, "herd_guardian_detections", "uq_hg_detection_ml_assessment",
				true, "ml_assessment_id");
		assertIndex(connection, "herd_guardian_detections", "uq_hg_detection_context",
				true, "detection_id", "farm_id", "animal_id");
		assertIndex(connection, "herd_guardian_alerts", "uq_hg_alert_context",
				true, "alert_id", "farm_id", "animal_id");
		assertIndex(connection, "animal_health_profiles", "uq_animal_health_profile_animal",
				true, "animal_id", "farm_id");
		assertIndex(connection, "health_records", "uq_health_record_context",
				true, "record_id", "farm_id", "animal_id");
		assertIndex(connection, "animal_health_profiles", "idx_animal_health_profile_review",
				false, "farm_id", "next_review_at");
		assertIndex(connection, "health_records", "idx_health_record_farm_animal_time",
				false, "farm_id", "animal_id", "occurred_at", "record_id");
		assertIndex(connection, "health_records", "idx_health_record_type_time",
				false, "farm_id", "animal_id", "record_type", "occurred_at");
		assertIndex(connection, "vaccination_records", "idx_vaccination_farm_animal_due",
				false, "farm_id", "animal_id", "next_due_on");
		assertIndex(connection, "treatment_records", "idx_treatment_farm_animal_started",
				false, "farm_id", "animal_id", "started_on", "record_id");
		assertIndex(connection, "health_treatment_revisions", "uq_treatment_revision_number",
				true, "treatment_record_id", "revision_number");
		assertIndex(connection, "health_treatment_revisions", "idx_treatment_revision_history",
				false, "farm_id", "animal_id", "treatment_record_id", "revision_number");
		assertIndex(connection, "veterinary_visits", "idx_veterinary_visit_farm_animal_followup",
				false, "farm_id", "animal_id", "follow_up_on");
		assertIndex(connection, "veterinary_visit_related_records", "uq_vet_visit_related",
				true, "visit_record_id", "related_record_id");
		assertIndex(connection, "veterinary_visit_related_records", "idx_veterinary_visit_related_record",
				false, "farm_id", "animal_id", "related_record_id");
		assertIndex(connection, "health_reminders", "idx_health_reminder_due",
				false, "farm_id", "status", "due_at", "reminder_id");
		assertIndex(connection, "health_reminders", "idx_health_reminder_animal",
				false, "farm_id", "animal_id", "due_at", "reminder_id");
		assertIndex(connection, "health_record_alert_links", "uq_health_record_alert_link",
				true, "health_record_id", "alert_id");
		assertIndex(connection, "health_record_alert_links", "uq_health_record_detection_link",
				true, "health_record_id", "detection_id");
		assertIndex(connection, "health_record_alert_links", "idx_health_record_alert_links_animal",
				false, "farm_id", "animal_id", "linked_at");
		assertIndex(connection, "simulated_gateways", "uq_simulated_gateway_id_farm",
				true, "gateway_id", "farm_id");
		assertIndex(connection, "simulated_gateway_collar_assignments", "uq_sim_gateway_collar",
				true, "gateway_id", "collar_id");
		assertIndex(connection, "simulated_gateway_collar_assignments",
				"uq_sim_gateway_collar_assignment", true, "collar_id");
		assertIndex(connection, "simulated_gateway_health",
				"idx_sim_gateway_health_gateway_reported", false, "gateway_id", "last_reported_at");
		assertIndex(connection, "simulated_gateway_rejected_readings",
				"uq_sim_gateway_rejected_event", true, "collar_id", "event_uuid");
		assertIndex(connection, "simulated_gateway_retry_commands",
				"idx_sim_gateway_retry_pending", false, "gateway_id", "collar_id", "status", "requested_at");
		assertIndex(connection, "simulated_gateway_local_events",
				"idx_sim_gateway_local_events_time", false, "gateway_id", "farm_id", "occurred_at");

		assertForeignKey(connection, "herd_guardian_ml_assessments", "fk_hg_ml_assessment_reading",
				"reading_id:collar_telemetry_readings.reading_id:RESTRICT");
		assertForeignKey(connection, "herd_guardian_ml_assessments", "fk_hg_ml_assessment_animal_farm",
				"animal_id:animals.id:RESTRICT", "farm_id:animals.farm_id:RESTRICT");
		assertForeignKey(connection, "herd_guardian_ml_assessments", "fk_hg_ml_assessment_collar_farm",
				"collar_id:collars.id:RESTRICT", "farm_id:collars.farm_id:RESTRICT");
		assertForeignKey(connection, "herd_guardian_detections", "fk_hg_detection_ml_assessment",
				"ml_assessment_id:herd_guardian_ml_assessments.assessment_id:RESTRICT");
		assertForeignKey(connection, "animal_health_profiles", "fk_animal_health_profile_animal_farm",
				"animal_id:animals.id:RESTRICT", "farm_id:animals.farm_id:RESTRICT");
		assertForeignKey(connection, "animal_health_profiles", "fk_animal_health_profile_updated_by",
				"updated_by:users.id:RESTRICT");
		assertForeignKey(connection, "health_records", "fk_health_record_animal_farm",
				"animal_id:animals.id:RESTRICT", "farm_id:animals.farm_id:RESTRICT");
		assertForeignKey(connection, "health_records", "fk_health_record_created_by",
				"created_by:users.id:RESTRICT");
		assertForeignKey(connection, "vaccination_records", "fk_vaccination_health_record",
				"record_id:health_records.record_id:RESTRICT",
				"farm_id:health_records.farm_id:RESTRICT",
				"animal_id:health_records.animal_id:RESTRICT");
		assertForeignKey(connection, "treatment_records", "fk_treatment_health_record",
				"record_id:health_records.record_id:RESTRICT",
				"farm_id:health_records.farm_id:RESTRICT",
				"animal_id:health_records.animal_id:RESTRICT");
		assertForeignKey(connection, "treatment_records", "fk_treatment_updated_by",
				"updated_by:users.id:RESTRICT");
		assertForeignKey(connection, "health_treatment_revisions", "fk_treatment_revision_treatment",
				"treatment_record_id:treatment_records.record_id:RESTRICT",
				"farm_id:treatment_records.farm_id:RESTRICT",
				"animal_id:treatment_records.animal_id:RESTRICT");
		assertForeignKey(connection, "health_treatment_revisions", "fk_treatment_revision_changed_by",
				"changed_by:users.id:RESTRICT");
		assertForeignKey(connection, "veterinary_visits", "fk_veterinary_visit_health_record",
				"record_id:health_records.record_id:RESTRICT",
				"farm_id:health_records.farm_id:RESTRICT",
				"animal_id:health_records.animal_id:RESTRICT");
		assertForeignKey(connection, "veterinary_visit_related_records", "fk_vet_visit_related_visit",
				"visit_record_id:veterinary_visits.record_id:RESTRICT",
				"farm_id:veterinary_visits.farm_id:RESTRICT",
				"animal_id:veterinary_visits.animal_id:RESTRICT");
		assertForeignKey(connection, "veterinary_visit_related_records", "fk_vet_visit_related_record",
				"related_record_id:health_records.record_id:RESTRICT",
				"farm_id:health_records.farm_id:RESTRICT",
				"animal_id:health_records.animal_id:RESTRICT");
		assertForeignKey(connection, "veterinary_visit_related_records", "fk_vet_visit_related_linked_by",
				"linked_by:users.id:RESTRICT");
		assertForeignKey(connection, "health_reminders", "fk_health_reminder_animal_farm",
				"animal_id:animals.id:RESTRICT", "farm_id:animals.farm_id:RESTRICT");
		assertForeignKey(connection, "health_reminders", "fk_health_reminder_related_record",
				"related_record_id:health_records.record_id:RESTRICT",
				"farm_id:health_records.farm_id:RESTRICT",
				"animal_id:health_records.animal_id:RESTRICT");
		assertForeignKey(connection, "health_reminders", "fk_health_reminder_created_by",
				"created_by:users.id:RESTRICT");
		assertForeignKey(connection, "health_reminders", "fk_health_reminder_updated_by",
				"updated_by:users.id:RESTRICT");
		assertForeignKey(connection, "health_record_alert_links", "fk_health_record_alert_link_record",
				"health_record_id:health_records.record_id:RESTRICT",
				"farm_id:health_records.farm_id:RESTRICT",
				"animal_id:health_records.animal_id:RESTRICT");
		assertForeignKey(connection, "health_record_alert_links", "fk_health_record_alert_link_alert",
				"alert_id:herd_guardian_alerts.alert_id:RESTRICT",
				"farm_id:herd_guardian_alerts.farm_id:RESTRICT",
				"animal_id:herd_guardian_alerts.animal_id:RESTRICT");
		assertForeignKey(connection, "health_record_alert_links", "fk_health_record_alert_link_detection",
				"detection_id:herd_guardian_detections.detection_id:RESTRICT",
				"farm_id:herd_guardian_detections.farm_id:RESTRICT",
				"animal_id:herd_guardian_detections.animal_id:RESTRICT");
		assertForeignKey(connection, "health_record_alert_links", "fk_health_record_alert_link_user",
				"linked_by:users.id:RESTRICT");
		assertForeignKey(connection, "simulated_gateways", "fk_simulated_gateway_farm",
				"farm_id:farms.id:RESTRICT");
		assertForeignKey(connection, "simulated_gateway_collar_assignments",
				"fk_sim_gateway_assignment_gateway",
				"gateway_id:simulated_gateways.gateway_id:RESTRICT",
				"farm_id:simulated_gateways.farm_id:RESTRICT");
		assertForeignKey(connection, "simulated_gateway_collar_assignments",
				"fk_sim_gateway_assignment_collar",
				"collar_id:collars.id:RESTRICT", "farm_id:collars.farm_id:RESTRICT");
		assertForeignKey(connection, "simulated_gateway_health", "fk_sim_gateway_health_assignment",
				"gateway_id:simulated_gateway_collar_assignments.gateway_id:RESTRICT",
				"collar_id:simulated_gateway_collar_assignments.collar_id:RESTRICT");
		assertForeignKey(connection, "simulated_gateway_rejected_readings",
				"fk_sim_gateway_rejected_assignment",
				"gateway_id:simulated_gateway_collar_assignments.gateway_id:RESTRICT",
				"collar_id:simulated_gateway_collar_assignments.collar_id:RESTRICT");
		assertForeignKey(connection, "simulated_gateway_retry_commands",
				"fk_sim_gateway_retry_rejection",
				"collar_id:simulated_gateway_rejected_readings.collar_id:RESTRICT",
				"event_uuid:simulated_gateway_rejected_readings.event_uuid:RESTRICT");
		assertForeignKey(connection, "simulated_gateway_local_events",
				"fk_sim_gateway_local_event_assignment",
				"gateway_id:simulated_gateway_collar_assignments.gateway_id:RESTRICT",
				"collar_id:simulated_gateway_collar_assignments.collar_id:RESTRICT");

		assertCheckConstraint(connection, "animal_health_profiles", "chk_animal_health_profile_status");
		assertCheckConstraint(connection, "animal_health_profiles", "chk_animal_health_profile_review_dates");
		assertCheckConstraint(connection, "health_records", "chk_health_record_type");
		assertCheckConstraint(connection, "vaccination_records", "chk_vaccination_due_date");
		assertCheckConstraint(connection, "treatment_records", "chk_treatment_date_range");
		assertCheckConstraint(connection, "health_treatment_revisions", "chk_treatment_revision_number");
		assertCheckConstraint(connection, "veterinary_visits", "chk_veterinary_visit_follow_up");
		assertCheckConstraint(connection, "veterinary_visit_related_records", "chk_vet_visit_not_related_to_self");
		assertCheckConstraint(connection, "health_reminders", "chk_health_reminder_type");
		assertCheckConstraint(connection, "health_reminders", "chk_health_reminder_status");
		assertCheckConstraint(connection, "health_reminders", "chk_health_reminder_completion");
		assertCheckConstraint(connection, "health_record_alert_links", "chk_health_record_alert_link_target");
		assertCheckConstraint(connection, "simulated_gateway_rejected_readings",
				"chk_sim_gateway_rejected_status");
		assertCheckConstraint(connection, "simulated_gateway_local_events",
				"chk_sim_gateway_local_event_type");
		assertCheckConstraint(connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_status");
		assertCheckConstraint(connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_origin");
		assertCheckConstraint(
				connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_training_origin");
		assertCheckConstraint(connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_score");
		assertCheckConstraint(
				connection, "herd_guardian_ml_assessments", "chk_hg_ml_assessment_probability");
	}

	private void assertV14Schema(Connection connection) throws Exception {
		assertThat(tableExists(connection, "fcm_device_registrations")).isTrue();
		assertThat(tableExists(connection, "smart_response_push_deliveries")).isTrue();
		assertThat(tableExists(connection, "smart_response_push_attempts")).isTrue();

		assertThat(columnDataType(connection, "fcm_device_registrations", "registration_target_ciphertext"))
				.isEqualTo("varbinary");
		assertThat(columnIsNullable(connection, "fcm_device_registrations", "registration_target_ciphertext"))
				.isTrue();
		assertThat(columnIsNullable(connection, "fcm_device_registrations", "registration_target_hash"))
				.isTrue();
		assertThat(columnDefault(connection, "fcm_device_registrations", "active"))
				.isEqualTo("1");
		assertThat(columnIsNullable(connection, "fcm_device_registrations", "active"))
				.isFalse();
		assertCheckConstraint(connection, "fcm_device_registrations", "chk_fcm_device_platform");
		assertCheckConstraint(connection, "fcm_device_registrations", "chk_fcm_device_active_time");
		assertCheckConstraint(
				connection, "fcm_device_registrations", "chk_fcm_device_registration_target_state");

		assertThat(columnDataType(connection, "smart_response_push_deliveries", "status"))
				.isEqualTo("varchar");
		assertThat(columnIsNullable(connection, "smart_response_push_deliveries", "status"))
				.isFalse();
		assertThat(columnDefault(connection, "smart_response_push_deliveries", "attempt_count"))
				.isEqualTo("0");
		assertCheckConstraint(
				connection, "smart_response_push_deliveries", "chk_sr_push_delivery_status");
		assertCheckConstraint(
				connection, "smart_response_push_deliveries", "chk_sr_push_submission_time");
		assertCheckConstraint(
				connection, "smart_response_push_deliveries", "chk_sr_push_receipt_time");
		assertCheckConstraint(
				connection, "smart_response_push_deliveries", "chk_sr_push_open_time");
		assertCheckConstraint(
				connection, "smart_response_push_attempts", "chk_sr_push_attempt_outcome");

		assertIndex(
				connection, "fcm_device_registrations", "uq_fcm_device_user_installation",
				true, "user_id", "installation_id");
		assertIndex(
				connection, "fcm_device_registrations", "uq_fcm_device_target_hash",
				true, "registration_target_hash");
		assertIndex(
				connection, "smart_response_push_deliveries", "uq_sr_push_notification_device",
				true, "notification_id", "device_id");
		assertIndex(
				connection, "smart_response_push_deliveries", "uq_sr_push_idempotency",
				true, "idempotency_key");
		assertIndex(
				connection, "smart_response_push_deliveries", "idx_sr_push_delivery_due",
				false, "status", "next_attempt_at", "push_delivery_id");
		assertIndex(
				connection, "smart_response_push_attempts", "uq_sr_push_attempt_number",
				true, "push_delivery_id", "attempt_number");

		assertForeignKey(
				connection, "fcm_device_registrations", "fk_fcm_device_user",
				"user_id:users.id:CASCADE");
		assertForeignKey(
				connection, "smart_response_push_deliveries", "fk_sr_push_delivery_notification",
				"notification_id:smart_response_notifications.notification_id:CASCADE");
		assertForeignKey(
				connection, "smart_response_push_deliveries", "fk_sr_push_delivery_device",
				"device_id:fcm_device_registrations.device_id:RESTRICT");
		assertForeignKey(
				connection, "smart_response_push_attempts", "fk_sr_push_attempt_delivery",
				"push_delivery_id:smart_response_push_deliveries.push_delivery_id:CASCADE");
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

	private String columnDataType(Connection connection, String tableName, String columnName)
			throws Exception {
		try (PreparedStatement statement = connection.prepareStatement(
				"SELECT data_type FROM information_schema.columns "
						+ "WHERE table_schema = ? AND table_name = ? AND column_name = ?")) {
			statement.setString(1, VALIDATION_SCHEMA);
			statement.setString(2, tableName);
			statement.setString(3, columnName);
			try (ResultSet result = statement.executeQuery()) {
				assertThat(result.next()).isTrue();
				return result.getString(1);
			}
		}
	}

	private String columnDefault(Connection connection, String tableName, String columnName)
			throws Exception {
		try (PreparedStatement statement = connection.prepareStatement(
				"SELECT column_default FROM information_schema.columns "
						+ "WHERE table_schema = ? AND table_name = ? AND column_name = ?")) {
			statement.setString(1, VALIDATION_SCHEMA);
			statement.setString(2, tableName);
			statement.setString(3, columnName);
			try (ResultSet result = statement.executeQuery()) {
				assertThat(result.next()).isTrue();
				return result.getString(1);
			}
		}
	}

	private String seedOtpChallengeAtAttemptLimit(String schemaUrl, String username, String password)
			throws Exception {
		try (Connection connection = DriverManager.getConnection(schemaUrl, username, password)) {
			long userId;
			try (PreparedStatement statement = connection.prepareStatement(
					"INSERT INTO users (email, password_hash, full_name) VALUES (?, ?, ?)",
					Statement.RETURN_GENERATED_KEYS)) {
				statement.setString(1, "schema-validation-" + UUID.randomUUID() + "@example.test");
				statement.setString(2, "schema-validation-only-hash");
				statement.setString(3, "Schema Validation");
				assertThat(statement.executeUpdate()).isEqualTo(1);
				try (ResultSet keys = statement.getGeneratedKeys()) {
					assertThat(keys.next()).isTrue();
					userId = keys.getLong(1);
				}
			}

			String challengeId = UUID.randomUUID().toString();
			Instant createdAt = Instant.now().minusSeconds(1);
			try (PreparedStatement statement = connection.prepareStatement("""
					INSERT INTO auth_otp_challenges (
						challenge_id, user_id, purpose, otp_hash, attempt_count,
						created_at, last_sent_at, expires_at)
					VALUES (?, ?, 'LOGIN', ?, 5, ?, ?, ?)
					""")) {
				statement.setString(1, challengeId);
				statement.setLong(2, userId);
				statement.setBytes(3, new byte[32]);
				statement.setTimestamp(4, java.sql.Timestamp.from(createdAt));
				statement.setTimestamp(5, java.sql.Timestamp.from(createdAt));
				statement.setTimestamp(6, java.sql.Timestamp.from(createdAt.plusSeconds(300)));
				assertThat(statement.executeUpdate()).isEqualTo(1);
			}
			return challengeId;
		}
	}

	private void assertOtpAttemptCount(
			String schemaUrl, String username, String password, String challengeId, int expected)
			throws Exception {
		try (Connection connection = DriverManager.getConnection(schemaUrl, username, password);
				PreparedStatement statement = connection.prepareStatement(
						"SELECT attempt_count FROM auth_otp_challenges WHERE challenge_id = ?")) {
			statement.setString(1, challengeId);
			try (ResultSet result = statement.executeQuery()) {
				assertThat(result.next()).isTrue();
				assertThat(result.getInt(1)).isEqualTo(expected);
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
