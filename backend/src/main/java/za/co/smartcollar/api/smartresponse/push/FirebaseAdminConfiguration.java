package za.co.smartcollar.api.smartresponse.push;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.FirebaseMessaging;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
@EnableConfigurationProperties(FcmProperties.class)
class FirebaseAdminConfiguration {

	@Bean(destroyMethod = "delete")
	@ConditionalOnProperty(name = "smartcollar.fcm.firebase-admin-enabled", havingValue = "true")
	FirebaseApp firebaseApp(FcmProperties properties) throws IOException {
		GoogleCredentials credentials;
		if (properties.getCredentialsLocation().isBlank()) {
			credentials = GoogleCredentials.getApplicationDefault();
		} else {
			try (var input = Files.newInputStream(Path.of(properties.getCredentialsLocation()))) {
				credentials = GoogleCredentials.fromStream(input);
			}
		}
		FirebaseOptions options = FirebaseOptions.builder()
				.setCredentials(credentials)
				.setProjectId(properties.getProjectId())
				.build();
		return FirebaseApp.initializeApp(options, "smartcollar-fcm");
	}

	@Bean
	@ConditionalOnProperty(name = "smartcollar.fcm.firebase-admin-enabled", havingValue = "true")
	FirebaseMessaging firebaseMessaging(FirebaseApp firebaseApp) {
		return FirebaseMessaging.getInstance(firebaseApp);
	}
}
