package za.co.smartcollar.api.entity;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "farms")
public class Farm {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	private Long id;

	@Column(name = "name", nullable = false, length = 150)
	private String name;

	@Column(name = "description", length = 500)
	private String description;

	@Column(name = "address_line", length = 255)
	private String addressLine;

	@Column(name = "locality", length = 120)
	private String locality;

	@Column(name = "region", length = 120)
	private String region;

	@Column(name = "country", length = 120)
	private String country;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	@JsonIgnore
	@OneToMany(mappedBy = "farm", fetch = FetchType.LAZY)
	private List<FarmMember> members = new ArrayList<>();

	@JsonIgnore
	@OneToMany(mappedBy = "farm", fetch = FetchType.LAZY)
	private List<Animal> animals = new ArrayList<>();

	@JsonIgnore
	@OneToMany(mappedBy = "farm", fetch = FetchType.LAZY)
	private List<Collar> collars = new ArrayList<>();

	protected Farm() {
	}

	public Farm(String name) {
		this.name = name;
	}

	public Long getId() {
		return id;
	}

	public void setId(Long id) {
		this.id = id;
	}

	public String getName() {
		return name;
	}

	public void setName(String name) {
		this.name = name;
	}

	public String getDescription() {
		return description;
	}

	public void setDescription(String description) {
		this.description = description;
	}

	public String getAddressLine() {
		return addressLine;
	}

	public void setAddressLine(String addressLine) {
		this.addressLine = addressLine;
	}

	public String getLocality() {
		return locality;
	}

	public void setLocality(String locality) {
		this.locality = locality;
	}

	public String getRegion() {
		return region;
	}

	public void setRegion(String region) {
		this.region = region;
	}

	public String getCountry() {
		return country;
	}

	public void setCountry(String country) {
		this.country = country;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getUpdatedAt() {
		return updatedAt;
	}

	@JsonIgnore
	public List<FarmMember> getMembers() {
		return members;
	}

	public void setMembers(List<FarmMember> members) {
		this.members = members;
	}

	@JsonIgnore
	public List<Animal> getAnimals() {
		return animals;
	}

	public void setAnimals(List<Animal> animals) {
		this.animals = animals;
	}

	@JsonIgnore
	public List<Collar> getCollars() {
		return collars;
	}

	public void setCollars(List<Collar> collars) {
		this.collars = collars;
	}
}
