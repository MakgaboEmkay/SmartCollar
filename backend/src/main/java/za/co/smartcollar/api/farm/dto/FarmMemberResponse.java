package za.co.smartcollar.api.farm.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.FarmMember;

public record FarmMemberResponse(
		Long farmId,
		Long userId,
		String fullName,
		String role,
		Instant createdAt) {

	public static FarmMemberResponse from(FarmMember member) {
		return new FarmMemberResponse(
				member.getId().getFarmId(),
				member.getId().getUserId(),
				member.getUser().getFullName(),
				member.getRole(),
				member.getCreatedAt());
	}
}
