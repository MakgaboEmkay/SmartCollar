package za.co.smartcollar.api.entity;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;

@Entity
@Table(name = "sensors", uniqueConstraints = {
		@UniqueConstraint(name = "uq_sensors_collar_sensor_key", columnNames = { "collar_id", "sensor_key" })
})
public class Sensor {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	private Long id;

	@JsonIgnore
	@ManyToOne(fetch = FetchType.LAZY, optional = false)
	@JoinColumn(name = "farm_id", nullable = false)
	private Farm farm;

	@JsonIgnore
	@ManyToOne(fetch = FetchType.LAZY, optional = false)
	@JoinColumn(name = "collar_id", referencedColumnName = "id", insertable = false, updatable = false, nullable = false)
	private Collar collar;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "sensor_key", nullable = false, length = 64)
	private String sensorKey;

	@Column(name = "sensor_type", nullable = false, length = 64)
	private String sensorType;

	@Column(name = "unit", length = 32)
	private String unit;

	@Column(name = "is_enabled", nullable = false)
	private boolean enabled = true;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	protected Sensor() {
	}

	public Sensor(Farm farm, Collar collar, String sensorKey, String sensorType) {
		this.farm = farm;
		this.collar = collar;
		this.collarId = collar.getId();
		this.sensorKey = sensorKey;
		this.sensorType = sensorType;
	}

	public Long getId() {
		return id;
	}

	public void setId(Long id) {
		this.id = id;
	}

	@JsonIgnore
	public Farm getFarm() {
		return farm;
	}

	public void setFarm(Farm farm) {
		this.farm = farm;
	}

	@JsonIgnore
	public Collar getCollar() {
		return collar;
	}

	public void setCollar(Collar collar) {
		this.collar = collar;
		this.collarId = collar == null ? null : collar.getId();
	}

	public Long getCollarId() {
		return collarId;
	}

	public void setCollarId(Long collarId) {
		this.collarId = collarId;
	}

	public String getSensorKey() {
		return sensorKey;
	}

	public void setSensorKey(String sensorKey) {
		this.sensorKey = sensorKey;
	}

	public String getSensorType() {
		return sensorType;
	}

	public void setSensorType(String sensorType) {
		this.sensorType = sensorType;
	}

	public String getUnit() {
		return unit;
	}

	public void setUnit(String unit) {
		this.unit = unit;
	}

	public boolean isEnabled() {
		return enabled;
	}

	public void setEnabled(boolean enabled) {
		this.enabled = enabled;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getUpdatedAt() {
		return updatedAt;
	}
}
