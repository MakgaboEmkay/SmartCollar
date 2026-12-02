package za.co.smartcollar.api.herdguardian.ml;

import za.co.smartcollar.api.entity.TelemetryReading;

public interface MlInferenceGateway {

	MlInferenceOutcome infer(TelemetryReading reading, Long animalId);
}
