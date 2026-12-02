package za.co.smartcollar.api.auth;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;

@TestConfiguration
public class TestOtpEmailConfiguration {

	@Bean
	@Primary
	TestOtpEmailSender testOtpEmailSender() {
		return new TestOtpEmailSender();
	}
}
