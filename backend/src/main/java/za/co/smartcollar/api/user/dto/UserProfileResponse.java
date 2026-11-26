package za.co.smartcollar.api.user.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.User;

public record UserProfileResponse(
		Long id,
		String email,
		String fullName,
		String phoneNumber,
		Instant createdAt,
		Instant updatedAt) {

	public static UserProfileResponse from(User user) {
		return new UserProfileResponse(
				user.getId(),
				user.getEmail(),
				user.getFullName(),
				user.getPhoneNumber(),
				user.getCreatedAt(),
				user.getUpdatedAt());
	}
}
