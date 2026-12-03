package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import java.time.LocalDate;

@Entity
@Table(name = "vaccination_records", indexes = {
		@Index(name = "idx_vaccination_farm_animal_due", columnList = "farm_id, animal_id, next_due_on")
})
public class VaccinationRecord {

	@Id
	@Column(name = "record_id")
	private Long recordId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "vaccination_name", nullable = false, length = 160)
	private String vaccinationName;

	@Column(name = "vaccination_type", length = 80)
	private String vaccinationType;

	@Column(name = "administered_on", nullable = false)
	private LocalDate administeredOn;

	@Column(name = "next_due_on")
	private LocalDate nextDueOn;

	@Column(name = "product_details", columnDefinition = "TEXT")
	private String productDetails;

	@Column(name = "administered_by", length = 160)
	private String administeredBy;

	@Column(name = "notes", columnDefinition = "TEXT")
	private String notes;

	@Column(name = "supporting_reference", length = 255)
	private String supportingReference;

	protected VaccinationRecord() {
	}

	public VaccinationRecord(
			Long recordId,
			Long farmId,
			Long animalId,
			String vaccinationName,
			String vaccinationType,
			LocalDate administeredOn,
			LocalDate nextDueOn,
			String productDetails,
			String administeredBy,
			String notes,
			String supportingReference) {
		this.recordId = recordId;
		this.farmId = farmId;
		this.animalId = animalId;
		this.vaccinationName = vaccinationName;
		this.vaccinationType = vaccinationType;
		this.administeredOn = administeredOn;
		this.nextDueOn = nextDueOn;
		this.productDetails = productDetails;
		this.administeredBy = administeredBy;
		this.notes = notes;
		this.supportingReference = supportingReference;
	}

	public Long getRecordId() { return recordId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public String getVaccinationName() { return vaccinationName; }
	public String getVaccinationType() { return vaccinationType; }
	public LocalDate getAdministeredOn() { return administeredOn; }
	public LocalDate getNextDueOn() { return nextDueOn; }
	public String getProductDetails() { return productDetails; }
	public String getAdministeredBy() { return administeredBy; }
	public String getNotes() { return notes; }
	public String getSupportingReference() { return supportingReference; }
}
