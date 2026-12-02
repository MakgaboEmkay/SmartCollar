package za.co.smartcollar.api.auth.otp;

import za.co.smartcollar.api.auth.dto.OtpChallengeResponse;

public record OtpChallengeIssue(OtpChallengeResponse response, boolean deliveryFailed) {
}
