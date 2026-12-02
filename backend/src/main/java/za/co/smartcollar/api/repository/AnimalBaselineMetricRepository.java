package za.co.smartcollar.api.repository;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.AnimalBaselineMetric;

public interface AnimalBaselineMetricRepository extends JpaRepository<AnimalBaselineMetric, Long> {

	List<AnimalBaselineMetric> findAllByBaselineIdOrderByMetricNameAscHourOfDayUtcAscCategoryValueAsc(
			Long baselineId);

	void deleteAllByBaselineId(Long baselineId);
}
