package za.co.smartcollar.api.smartinsights;

import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;

@RestController
@RequestMapping("/api/farms/{farmId}/smart-insights")
public class SmartInsightsController {

	private static final MediaType CSV_MEDIA_TYPE = new MediaType("text", "csv", StandardCharsets.UTF_8);

	private final SmartInsightsService insightsService;
	private final SmartInsightsCsvWriter csvWriter;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public SmartInsightsController(
			SmartInsightsService insightsService,
			SmartInsightsCsvWriter csvWriter,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.insightsService = insightsService;
		this.csvWriter = csvWriter;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping
	public ResponseEntity<SmartInsightsResponse> overview(
			@PathVariable Long farmId,
			@RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
			@RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
			@RequestParam(defaultValue = "ALL") String dataOrigin) {
		return noStore(insightsService.overview(
				authenticatedUserIdService.requireCurrentUserId(), farmId, from, to, dataOrigin));
	}

	@GetMapping(value = "/report.csv", produces = "text/csv")
	public ResponseEntity<byte[]> csvReport(
			@PathVariable Long farmId,
			@RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
			@RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
			@RequestParam(defaultValue = "ALL") String dataOrigin) {
		SmartInsightsResponse report = insightsService.overview(
				authenticatedUserIdService.requireCurrentUserId(), farmId, from, to, dataOrigin);
		String filename = "smart-insights-farm-" + farmId + "-" + report.from() + "-" + report.to() + ".csv";
		return ResponseEntity.ok()
				.cacheControl(CacheControl.noStore())
				.contentType(CSV_MEDIA_TYPE)
				.header(HttpHeaders.CONTENT_DISPOSITION,
						ContentDisposition.attachment().filename(filename, StandardCharsets.UTF_8).build().toString())
				.body(csvWriter.write(report).getBytes(StandardCharsets.UTF_8));
	}

	private static <T> ResponseEntity<T> noStore(T body) {
		return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
	}
}
