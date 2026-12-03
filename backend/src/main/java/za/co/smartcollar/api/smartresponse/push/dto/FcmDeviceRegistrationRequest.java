package za.co.smartcollar.api.smartresponse.push.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import za.co.smartcollar.api.smartresponse.push.FcmPlatform;

public record FcmDeviceRegistrationRequest(
		@NotBlank
		@Size(max = 64)
		@Pattern(regexp = "[A-Za-z0-9._:-]+")
		String installationId,
		@NotNull FcmPlatform platform,
		@NotBlank @Size(max = 256) String fid) {
}
