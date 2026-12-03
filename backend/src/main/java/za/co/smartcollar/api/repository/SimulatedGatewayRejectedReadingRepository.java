package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.SimulatedGatewayRejectedReading;

public interface SimulatedGatewayRejectedReadingRepository
		extends JpaRepository<SimulatedGatewayRejectedReading, Long> {

	Optional<SimulatedGatewayRejectedReading> findByGatewayIdAndCollarIdAndEventUuid(
			String gatewayId, Long collarId, String eventUuid);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select rejected from SimulatedGatewayRejectedReading rejected
			where rejected.gatewayId = :gatewayId
				and rejected.collarId = :collarId
				and rejected.eventUuid = :eventUuid
			""")
	Optional<SimulatedGatewayRejectedReading> findByGatewayIdAndCollarIdAndEventUuidForUpdate(
			@Param("gatewayId") String gatewayId,
			@Param("collarId") Long collarId,
			@Param("eventUuid") String eventUuid);

	Optional<SimulatedGatewayRejectedReading> findByCollarIdAndEventUuid(
			Long collarId, String eventUuid);

	List<SimulatedGatewayRejectedReading> findAllByGatewayIdAndFarmIdOrderByLastReportedAtDesc(
			String gatewayId, Long farmId);

	List<SimulatedGatewayRejectedReading> findAllByGatewayIdAndCollarIdAndStatusNot(
			String gatewayId, Long collarId, String status);
}
