package za.co.smartcollar.api.herdguardian;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;

final class HerdGuardianStatistics {

	private HerdGuardianStatistics() {
	}

	static BigDecimal median(List<BigDecimal> values) {
		if (values.isEmpty()) {
			throw new IllegalArgumentException("Median requires at least one observation");
		}
		List<BigDecimal> ordered = values.stream().sorted().toList();
		int middle = ordered.size() / 2;
		if (ordered.size() % 2 == 1) {
			return ordered.get(middle);
		}
		return ordered.get(middle - 1).add(ordered.get(middle))
				.divide(BigDecimal.valueOf(2), 8, RoundingMode.HALF_UP);
	}

	static BigDecimal medianAbsoluteDeviation(List<BigDecimal> values, BigDecimal median) {
		List<BigDecimal> deviations = values.stream()
				.map(value -> value.subtract(median).abs())
				.toList();
		return median(deviations);
	}

	static BigDecimal robustRadius(List<BigDecimal> values, BigDecimal median, BigDecimal floor) {
		BigDecimal mad = medianAbsoluteDeviation(values, median);
		BigDecimal scaledMad = mad.multiply(new BigDecimal("1.4826"));
		return scaledMad.max(floor).multiply(BigDecimal.valueOf(3));
	}

	static BigDecimal[] expectedRange(List<BigDecimal> values, BigDecimal median, BigDecimal floor) {
		BigDecimal radius = robustRadius(values, median, floor);
		return new BigDecimal[] {
				median.subtract(radius),
				median.add(radius)
		};
	}

	static BigDecimal medianDoubles(List<Double> values) {
		List<BigDecimal> decimals = values.stream().map(BigDecimal::valueOf).toList();
		return median(decimals);
	}

	static BigDecimal distanceMeters(
			double latitudeA, double longitudeA, double latitudeB, double longitudeB) {
		double latA = Math.toRadians(latitudeA);
		double latB = Math.toRadians(latitudeB);
		double latDelta = latB - latA;
		double longitudeDelta = Math.toRadians(longitudeB - longitudeA);
		double haversine = Math.sin(latDelta / 2) * Math.sin(latDelta / 2)
				+ Math.cos(latA) * Math.cos(latB)
						* Math.sin(longitudeDelta / 2) * Math.sin(longitudeDelta / 2);
		double distance = 2 * 6_371_000 * Math.asin(Math.sqrt(Math.min(1, haversine)));
		return BigDecimal.valueOf(distance).setScale(3, RoundingMode.HALF_UP);
	}

	static String confidence(int count, int minimumSamples) {
		if (count < minimumSamples) {
			return "INSUFFICIENT_DATA";
		}
		if (count < 20) {
			return "LOW";
		}
		if (count < 50) {
			return "MODERATE";
		}
		return "HIGH";
	}

}
