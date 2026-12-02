package za.co.smartcollar.api.smartresponse;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

@Configuration
@EnableScheduling
@EnableConfigurationProperties(SmartResponseProperties.class)
class SmartResponseConfiguration {
}
