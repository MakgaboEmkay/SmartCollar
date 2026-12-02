package za.co.smartcollar.api.telemetry;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;

@Configuration
@EnableConfigurationProperties(TelemetryProperties.class)
class TelemetryConfiguration {
}
