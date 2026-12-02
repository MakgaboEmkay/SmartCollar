package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.math.BigDecimal;

@Entity
@Table(name = "herd_guardian_baseline_metrics", uniqueConstraints = {
		@UniqueConstraint(name = "uq_hg_baseline_metric", columnNames = {
				"baseline_id", "metric_name", "hour_of_day_utc", "category_value"
		})
})
public class AnimalBaselineMetric {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "metric_id")
	private Long metricId;

	@Column(name = "baseline_id", nullable = false)
	private Long baselineId;

	@Column(name = "metric_name", nullable = false, length = 40)
	private String metricName;

	@Column(name = "hour_of_day_utc", nullable = false)
	private short hourOfDayUtc;

	@Column(name = "category_value", nullable = false, length = 16)
	private String categoryValue;

	@Column(name = "sample_count", nullable = false)
	private int sampleCount;

	@Column(name = "occurrence_count", nullable = false)
	private int occurrenceCount;

	@Column(name = "median_value", precision = 20, scale = 8)
	private BigDecimal medianValue;

	@Column(name = "mad_value", precision = 20, scale = 8)
	private BigDecimal madValue;

	@Column(name = "lower_bound", precision = 20, scale = 8)
	private BigDecimal lowerBound;

	@Column(name = "upper_bound", precision = 20, scale = 8)
	private BigDecimal upperBound;

	@Column(name = "center_latitude", precision = 9, scale = 6)
	private BigDecimal centerLatitude;

	@Column(name = "center_longitude", precision = 9, scale = 6)
	private BigDecimal centerLongitude;

	protected AnimalBaselineMetric() {
	}

	public AnimalBaselineMetric(
			Long baselineId,
			String metricName,
			short hourOfDayUtc,
			String categoryValue,
			int sampleCount,
			int occurrenceCount,
			BigDecimal medianValue,
			BigDecimal madValue,
			BigDecimal lowerBound,
			BigDecimal upperBound,
			BigDecimal centerLatitude,
			BigDecimal centerLongitude) {
		this.baselineId = baselineId;
		this.metricName = metricName;
		this.hourOfDayUtc = hourOfDayUtc;
		this.categoryValue = categoryValue;
		this.sampleCount = sampleCount;
		this.occurrenceCount = occurrenceCount;
		this.medianValue = medianValue;
		this.madValue = madValue;
		this.lowerBound = lowerBound;
		this.upperBound = upperBound;
		this.centerLatitude = centerLatitude;
		this.centerLongitude = centerLongitude;
	}

	public Long getMetricId() {
		return metricId;
	}

	public Long getBaselineId() {
		return baselineId;
	}

	public String getMetricName() {
		return metricName;
	}

	public short getHourOfDayUtc() {
		return hourOfDayUtc;
	}

	public String getCategoryValue() {
		return categoryValue;
	}

	public int getSampleCount() {
		return sampleCount;
	}

	public int getOccurrenceCount() {
		return occurrenceCount;
	}

	public BigDecimal getMedianValue() {
		return medianValue;
	}

	public BigDecimal getMadValue() {
		return madValue;
	}

	public BigDecimal getLowerBound() {
		return lowerBound;
	}

	public BigDecimal getUpperBound() {
		return upperBound;
	}

	public BigDecimal getCenterLatitude() {
		return centerLatitude;
	}

	public BigDecimal getCenterLongitude() {
		return centerLongitude;
	}
}
