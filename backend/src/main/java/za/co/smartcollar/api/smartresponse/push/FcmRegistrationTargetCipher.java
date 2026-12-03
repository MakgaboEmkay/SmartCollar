package za.co.smartcollar.api.smartresponse.push;

import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.Base64;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.stereotype.Component;

@Component
public class FcmRegistrationTargetCipher {

	private static final int NONCE_LENGTH = 12;
	private static final int TAG_LENGTH_BITS = 128;
	private final FcmProperties properties;
	private final SecureRandom secureRandom = new SecureRandom();

	public FcmRegistrationTargetCipher(FcmProperties properties) {
		this.properties = properties;
	}

	public byte[] encrypt(String registrationTarget) {
		byte[] nonce = new byte[NONCE_LENGTH];
		secureRandom.nextBytes(nonce);
		try {
			Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
			cipher.init(Cipher.ENCRYPT_MODE, key(), new GCMParameterSpec(TAG_LENGTH_BITS, nonce));
			byte[] encrypted = cipher.doFinal(
					registrationTarget.getBytes(java.nio.charset.StandardCharsets.UTF_8));
			byte[] result = Arrays.copyOf(nonce, nonce.length + encrypted.length);
			System.arraycopy(encrypted, 0, result, nonce.length, encrypted.length);
			return result;
		} catch (GeneralSecurityException exception) {
			throw new IllegalStateException("Unable to protect the Firebase registration target", exception);
		}
	}

	public String decrypt(byte[] ciphertext) {
		if (ciphertext == null || ciphertext.length <= NONCE_LENGTH) {
			throw new IllegalArgumentException("Invalid encrypted Firebase registration target");
		}
		byte[] nonce = Arrays.copyOfRange(ciphertext, 0, NONCE_LENGTH);
		byte[] encrypted = Arrays.copyOfRange(ciphertext, NONCE_LENGTH, ciphertext.length);
		try {
			Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
			cipher.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(TAG_LENGTH_BITS, nonce));
			return new String(cipher.doFinal(encrypted), java.nio.charset.StandardCharsets.UTF_8);
		} catch (GeneralSecurityException exception) {
			throw new IllegalStateException("Unable to read the encrypted Firebase registration target", exception);
		}
	}

	private SecretKeySpec key() {
		byte[] key = Base64.getDecoder().decode(properties.getRegistrationTargetEncryptionKeyBase64());
		if (key.length != 32) {
			throw new IllegalStateException("FCM registration target encryption key must decode to 32 bytes");
		}
		return new SecretKeySpec(key, "AES");
	}
}
