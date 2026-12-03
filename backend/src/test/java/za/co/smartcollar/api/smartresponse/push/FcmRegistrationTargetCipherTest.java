package za.co.smartcollar.api.smartresponse.push;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.Base64;
import org.junit.jupiter.api.Test;

class FcmRegistrationTargetCipherTest {

	@Test
	void encryptsFirebaseRegistrationTargetsWithAuthenticatedCiphertext() {
		FcmProperties properties = new FcmProperties();
		properties.setRegistrationTargetEncryptionKeyBase64(Base64.getEncoder().encodeToString(new byte[32]));
		FcmRegistrationTargetCipher cipher = new FcmRegistrationTargetCipher(properties);

		byte[] first = cipher.encrypt("sample-firebase-installation-id");
		byte[] second = cipher.encrypt("sample-firebase-installation-id");

		assertThat(first).isNotEqualTo(second);
		assertThat(new String(first, java.nio.charset.StandardCharsets.UTF_8))
				.doesNotContain("sample-firebase-installation-id");
		assertThat(cipher.decrypt(first)).isEqualTo("sample-firebase-installation-id");
		assertThat(cipher.decrypt(second)).isEqualTo("sample-firebase-installation-id");
	}

	@Test
	void rejectsMalformedCiphertext() {
		FcmProperties properties = new FcmProperties();
		properties.setRegistrationTargetEncryptionKeyBase64(Base64.getEncoder().encodeToString(new byte[32]));

		assertThatThrownBy(() -> new FcmRegistrationTargetCipher(properties).decrypt(new byte[12]))
				.isInstanceOf(IllegalArgumentException.class);
	}
}
