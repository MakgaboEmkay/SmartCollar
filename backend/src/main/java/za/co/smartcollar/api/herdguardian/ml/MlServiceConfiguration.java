package za.co.smartcollar.api.herdguardian.ml;

import java.net.http.HttpClient;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

@Configuration
@EnableConfigurationProperties(MlServiceProperties.class)
class MlServiceConfiguration {

	@Bean
	RestClient mlServiceRestClient(MlServiceProperties properties) {
		HttpClient httpClient = HttpClient.newBuilder()
				.connectTimeout(properties.getConnectTimeout())
				.build();
		JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(httpClient);
		requestFactory.setReadTimeout(properties.getResponseTimeout());
		return RestClient.builder()
				.baseUrl(properties.getBaseUrl().toString())
				.requestFactory(requestFactory)
				.build();
	}
}
