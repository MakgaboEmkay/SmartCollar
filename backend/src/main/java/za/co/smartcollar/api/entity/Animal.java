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
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "animals", uniqueConstraints = {
		@UniqueConstraint(name = "uq_animals_farm_tag_identifier", columnNames = { "farm_id", "tag_identifier" }),
		@UniqueConstraint(name = "uq_animals_id_farm_id", columnNames = { "id", "farm_id" })
})
public class Animal {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	private Long id;

	@JsonIgnore
	@ManyToOne(fetch = FetchType.LAZY, optional = false)
	@JoinColumn(name = "farm_id", nullable = false)
	private Farm farm;

	@Column(name = "name", nullable = false, length = 120)
	private String name;

	@Column(name = "tag_identifier", length = 100)
	private String tagIdentifier;

	@Column(name = "species", nullable = false, length = 80)
	private String species;

	@Column(name = "breed", length = 120)
	private String breed;

	@Column(name = "sex", length = 16)
	private String sex;

	@Column(name = "date_of_birth")
	private LocalDate dateOfBirth;

	@Column(name = "notes", columnDefinition = "TEXT")
	private String notes;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	@JsonIgnore
	@OneToMany(mappedBy = "animal", fetch = FetchType.LAZY)
	private List<Collar> collars = new ArrayList<>();

	protected Animal() {
	}

	public Animal(Farm farm, String name, String species) {
		this.farm = farm;
		this.name = name;
		this.species = species;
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

	public String getName() {
		return name;
	}

	public void setName(String name) {
		this.name = name;
	}

	public String getTagIdentifier() {
		return tagIdentifier;
	}

	public void setTagIdentifier(String tagIdentifier) {
		this.tagIdentifier = tagIdentifier;
	}

	public String getSpecies() {
		return species;
	}

	public void setSpecies(String species) {
		this.species = species;
	}

	public String getBreed() {
		return breed;
	}

	public void setBreed(String breed) {
		this.breed = breed;
	}

	public String getSex() {
		return sex;
	}

	public void setSex(String sex) {
		this.sex = sex;
	}

	public LocalDate getDateOfBirth() {
		return dateOfBirth;
	}

	public void setDateOfBirth(LocalDate dateOfBirth) {
		this.dateOfBirth = dateOfBirth;
	}

	public String getNotes() {
		return notes;
	}

	public void setNotes(String notes) {
		this.notes = notes;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getUpdatedAt() {
		return updatedAt;
	}

	@JsonIgnore
	public List<Collar> getCollars() {
		return collars;
	}

	public void setCollars(List<Collar> collars) {
		this.collars = collars;
	}
}
