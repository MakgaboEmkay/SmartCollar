package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.LocalDate;

@Entity
@Table(name = "veterinary_visits", uniqueConstraints = {
		@UniqueConstraint(name = "uq_veterinary_visit_context",
				columnNames = { "record_id", "farm_id", "animal_id" })
}, indexes = {
		@Index(name = "idx_veterinary_visit_farm_animal_followup",
				columnList = "farm_id, animal_id, follow_up_on")
})
public class VeterinaryVisit {

	@Id
	@Column(name = "record_id")
	private Long recordId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "veterinarian_name", length = 160)
	private String veterinarianName;

	@Column(name = "practice_name", length = 160)
	private String practiceName;

	@Column(name = "visit_reason", nullable = false, columnDefinition = "TEXT")
	private String visitReason;

	@Column(name = "clinical_notes", columnDefinition = "TEXT")
	private String clinicalNotes;

	@Column(name = "findings", columnDefinition = "TEXT")
	private String findings;

	@Column(name = "recommendations", columnDefinition = "TEXT")
	private String recommendations;

	@Column(name = "visited_on", nullable = false)
	private LocalDate visitedOn;

	@Column(name = "follow_up_on")
	private LocalDate followUpOn;

	protected VeterinaryVisit() {
	}

	public VeterinaryVisit(
			Long recordId,
			Long farmId,
			Long animalId,
			String veterinarianName,
			String practiceName,
			String visitReason,
			String clinicalNotes,
			String findings,
			String recommendations,
			LocalDate visitedOn,
			LocalDate followUpOn) {
		this.recordId = recordId;
		this.farmId = farmId;
		this.animalId = animalId;
		this.veterinarianName = veterinarianName;
		this.practiceName = practiceName;
		this.visitReason = visitReason;
		this.clinicalNotes = clinicalNotes;
		this.findings = findings;
		this.recommendations = recommendations;
		this.visitedOn = visitedOn;
		this.followUpOn = followUpOn;
	}

	public Long getRecordId() { return recordId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public String getVeterinarianName() { return veterinarianName; }
	public String getPracticeName() { return practiceName; }
	public String getVisitReason() { return visitReason; }
	public String getClinicalNotes() { return clinicalNotes; }
	public String getFindings() { return findings; }
	public String getRecommendations() { return recommendations; }
	public LocalDate getVisitedOn() { return visitedOn; }
	public LocalDate getFollowUpOn() { return followUpOn; }
}
