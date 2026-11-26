package za.co.smartcollar.api.dto;

import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;

public final class Pagination {

	public static final int DEFAULT_SIZE = 20;
	public static final int MAX_SIZE = 100;

	private Pagination() {
	}

	public static Pageable byId(int page, int size) {
		validate(page, size);
		return PageRequest.of(page, size, Sort.by(Sort.Order.asc("id")));
	}

	public static Pageable byMemberId(int page, int size) {
		validate(page, size);
		return PageRequest.of(page, size);
	}

	private static void validate(int page, int size) {
		if (page < 0 || size < 1 || size > MAX_SIZE) {
			throw new IllegalArgumentException("Page must be non-negative and size must be between 1 and 100");
		}
	}
}
