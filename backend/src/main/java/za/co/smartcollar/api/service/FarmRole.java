package za.co.smartcollar.api.service;

import java.util.Arrays;
import java.util.Optional;

public enum FarmRole {
	OWNER,
	ADMIN,
	STAFF,
	VIEWER;

	public static Optional<FarmRole> fromStoredValue(String value) {
		return Arrays.stream(values())
				.filter(role -> role.name().equals(value))
				.findFirst();
	}
}
