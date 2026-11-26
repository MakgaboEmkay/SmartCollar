package za.co.smartcollar.api.dto;

import java.util.List;
import java.util.function.Function;
import org.springframework.data.domain.Page;

public record PageResponse<T>(
		List<T> content,
		int page,
		int size,
		long totalElements,
		int totalPages,
		boolean first,
		boolean last) {

	public static <S, T> PageResponse<T> from(Page<S> page, Function<S, T> mapper) {
		Page<T> mapped = page.map(mapper);
		return new PageResponse<>(
				mapped.getContent(),
				mapped.getNumber(),
				mapped.getSize(),
				mapped.getTotalElements(),
				mapped.getTotalPages(),
				mapped.isFirst(),
				mapped.isLast());
	}
}
