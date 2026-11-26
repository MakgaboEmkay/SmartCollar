package za.co.smartcollar.api.auth.dto;

import za.co.smartcollar.api.entity.User;

public record UserResponse(Long id, String email, String fullName, String phoneNumber) {

	public static UserResponse from(User user) {
		return new UserResponse(user.getId(), user.getEmail(), user.getFullName(), user.getPhoneNumber());
	}
}
