package za.co.smartcollar.api.auth.dto;

public record LoginResponse(String accessToken, String tokenType, long expiresIn, UserResponse user) {
}
