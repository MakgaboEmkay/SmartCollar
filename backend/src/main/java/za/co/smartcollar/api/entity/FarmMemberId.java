package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import java.io.Serializable;
import java.util.Objects;

@Embeddable
public class FarmMemberId implements Serializable {

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "user_id", nullable = false)
	private Long userId;

	protected FarmMemberId() {
	}

	public FarmMemberId(Long farmId, Long userId) {
		this.farmId = farmId;
		this.userId = userId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public void setFarmId(Long farmId) {
		this.farmId = farmId;
	}

	public Long getUserId() {
		return userId;
	}

	public void setUserId(Long userId) {
		this.userId = userId;
	}

	@Override
	public boolean equals(Object other) {
		if (this == other) {
			return true;
		}
		if (!(other instanceof FarmMemberId that)) {
			return false;
		}
		return Objects.equals(farmId, that.farmId) && Objects.equals(userId, that.userId);
	}

	@Override
	public int hashCode() {
		return Objects.hash(farmId, userId);
	}
}
