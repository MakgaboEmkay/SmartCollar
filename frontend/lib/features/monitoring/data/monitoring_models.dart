class TelemetryAnimalAssignmentResponse {
  const TelemetryAnimalAssignmentResponse({
    required this.assignmentId,
    required this.animalId,
    required this.startedAt,
    required this.endedAt,
  });

  final int assignmentId;
  final int animalId;
  final DateTime startedAt;
  final DateTime? endedAt;

  factory TelemetryAnimalAssignmentResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return TelemetryAnimalAssignmentResponse(
      assignmentId: _requiredInt(json, 'assignmentId'),
      animalId: _requiredInt(json, 'animalId'),
      startedAt: _requiredDateTime(json, 'startedAt'),
      endedAt: _optionalDateTime(json, 'endedAt'),
    );
  }

  Map<String, Object?> toJson() => {
    'assignmentId': assignmentId,
    'animalId': animalId,
    'startedAt': _dateTimeToJson(startedAt),
    'endedAt': _optionalDateTimeToJson(endedAt),
  };
}

class TelemetryReadingResponse {
  const TelemetryReadingResponse({
    required this.eventUuid,
    required this.measuredAt,
    required this.receivedAt,
    required this.animalAssignment,
    required this.gpsLatitude,
    required this.gpsLongitude,
    required this.gpsFixStatus,
    required this.activityPercent,
    required this.movementState,
    required this.temperatureC,
    required this.batteryPercent,
    required this.batteryCondition,
    required this.loraCommunicationStatus,
    required this.loraRssiDbm,
    required this.esp32Status,
    required this.dataOrigin,
    required this.schemaVersion,
  });

  final String eventUuid;
  final DateTime measuredAt;
  final DateTime receivedAt;
  final TelemetryAnimalAssignmentResponse? animalAssignment;
  final double? gpsLatitude;
  final double? gpsLongitude;
  final String? gpsFixStatus;
  final double? activityPercent;
  final String? movementState;
  final double? temperatureC;
  final double? batteryPercent;
  final String? batteryCondition;
  final String? loraCommunicationStatus;
  final int? loraRssiDbm;
  final String? esp32Status;
  final String dataOrigin;
  final int schemaVersion;

  factory TelemetryReadingResponse.fromJson(Map<String, dynamic> json) {
    final assignment = json['animalAssignment'];
    if (assignment != null && assignment is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid animalAssignment in telemetry response',
      );
    }

    return TelemetryReadingResponse(
      eventUuid: _requiredString(json, 'eventUuid'),
      measuredAt: _requiredDateTime(json, 'measuredAt'),
      receivedAt: _requiredDateTime(json, 'receivedAt'),
      animalAssignment: assignment == null
          ? null
          : TelemetryAnimalAssignmentResponse.fromJson(assignment),
      gpsLatitude: _optionalDouble(json, 'gpsLatitude'),
      gpsLongitude: _optionalDouble(json, 'gpsLongitude'),
      gpsFixStatus: _optionalString(json, 'gpsFixStatus'),
      activityPercent: _optionalDouble(json, 'activityPercent'),
      movementState: _optionalString(json, 'movementState'),
      temperatureC: _optionalDouble(json, 'temperatureC'),
      batteryPercent: _optionalDouble(json, 'batteryPercent'),
      batteryCondition: _optionalString(json, 'batteryCondition'),
      loraCommunicationStatus: _optionalString(json, 'loraCommunicationStatus'),
      loraRssiDbm: _optionalInt(json, 'loraRssiDbm'),
      esp32Status: _optionalString(json, 'esp32Status'),
      dataOrigin: _requiredString(json, 'dataOrigin'),
      schemaVersion: _requiredInt(json, 'schemaVersion'),
    );
  }

  Map<String, Object?> toJson() => {
    'eventUuid': eventUuid,
    'measuredAt': _dateTimeToJson(measuredAt),
    'receivedAt': _dateTimeToJson(receivedAt),
    'animalAssignment': animalAssignment?.toJson(),
    'gpsLatitude': gpsLatitude,
    'gpsLongitude': gpsLongitude,
    'gpsFixStatus': gpsFixStatus,
    'activityPercent': activityPercent,
    'movementState': movementState,
    'temperatureC': temperatureC,
    'batteryPercent': batteryPercent,
    'batteryCondition': batteryCondition,
    'loraCommunicationStatus': loraCommunicationStatus,
    'loraRssiDbm': loraRssiDbm,
    'esp32Status': esp32Status,
    'dataOrigin': dataOrigin,
    'schemaVersion': schemaVersion,
  };
}

class CollarResponse {
  const CollarResponse({
    required this.id,
    required this.farmId,
    required this.animalId,
    required this.collarType,
    required this.deviceIdentifier,
    required this.name,
    required this.active,
    required this.lastSeenAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int farmId;
  final int? animalId;
  final String collarType;
  final String? deviceIdentifier;
  final String? name;
  final bool active;
  final DateTime? lastSeenAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory CollarResponse.fromJson(Map<String, dynamic> json) {
    final active = json['active'];
    if (active is! bool) {
      throw const FormatException('Invalid active in collar response');
    }

    return CollarResponse(
      id: _requiredInt(json, 'id'),
      farmId: _requiredInt(json, 'farmId'),
      animalId: _optionalInt(json, 'animalId'),
      collarType: _requiredString(json, 'collarType'),
      deviceIdentifier: _optionalString(json, 'deviceIdentifier'),
      name: _optionalString(json, 'name'),
      active: active,
      lastSeenAt: _optionalDateTime(json, 'lastSeenAt'),
      createdAt: _requiredDateTime(json, 'createdAt'),
      updatedAt: _requiredDateTime(json, 'updatedAt'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'farmId': farmId,
    'animalId': animalId,
    'collarType': collarType,
    'deviceIdentifier': deviceIdentifier,
    'name': name,
    'active': active,
    'lastSeenAt': _optionalDateTimeToJson(lastSeenAt),
    'createdAt': _dateTimeToJson(createdAt),
    'updatedAt': _dateTimeToJson(updatedAt),
  };
}

class AnimalResponse {
  const AnimalResponse({
    required this.id,
    required this.farmId,
    required this.name,
    required this.tagIdentifier,
    required this.species,
    required this.breed,
    required this.sex,
    required this.dateOfBirth,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int farmId;
  final String name;
  final String? tagIdentifier;
  final String species;
  final String? breed;
  final String? sex;
  final DateTime? dateOfBirth;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory AnimalResponse.fromJson(Map<String, dynamic> json) {
    return AnimalResponse(
      id: _requiredInt(json, 'id'),
      farmId: _requiredInt(json, 'farmId'),
      name: _requiredString(json, 'name'),
      tagIdentifier: _optionalString(json, 'tagIdentifier'),
      species: _requiredString(json, 'species'),
      breed: _optionalString(json, 'breed'),
      sex: _optionalString(json, 'sex'),
      dateOfBirth: _optionalDateOnly(json, 'dateOfBirth'),
      notes: _optionalString(json, 'notes'),
      createdAt: _requiredDateTime(json, 'createdAt'),
      updatedAt: _requiredDateTime(json, 'updatedAt'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'farmId': farmId,
    'name': name,
    'tagIdentifier': tagIdentifier,
    'species': species,
    'breed': breed,
    'sex': sex,
    'dateOfBirth': _optionalDateOnlyToJson(dateOfBirth),
    'notes': notes,
    'createdAt': _dateTimeToJson(createdAt),
    'updatedAt': _dateTimeToJson(updatedAt),
  };
}

class SimulatorGatewayHealthResponse {
  const SimulatorGatewayHealthResponse({
    required this.collarId,
    required this.farmId,
    required this.gatewayMode,
    required this.gatewayType,
    required this.gatewayId,
    required this.gatewayName,
    required this.connectivityState,
    required this.connectedCollarCount,
    required this.lastReportedAt,
    required this.queuedTelemetryCount,
    required this.rejectedTelemetryCount,
    required this.oldestPendingAt,
    required this.lastSuccessfulSyncAt,
    required this.gatewayPendingTelemetryCount,
    required this.gatewayRejectedTelemetryCount,
    required this.gatewayOldestPendingAt,
    required this.gatewayLastSuccessfulSyncAt,
    required this.gatewayLocalEventCount,
    required this.synchronizationFailureCount,
    required this.canRetryRejectedReadings,
    required this.rejectedReadings,
  });

  final int collarId;
  final int farmId;
  final String gatewayMode;
  final String? gatewayType;
  final String? gatewayId;
  final String? gatewayName;
  final String connectivityState;
  final int connectedCollarCount;
  final DateTime? lastReportedAt;
  final int queuedTelemetryCount;
  final int rejectedTelemetryCount;
  final DateTime? oldestPendingAt;
  final DateTime? lastSuccessfulSyncAt;
  final int gatewayPendingTelemetryCount;
  final int gatewayRejectedTelemetryCount;
  final DateTime? gatewayOldestPendingAt;
  final DateTime? gatewayLastSuccessfulSyncAt;
  final int gatewayLocalEventCount;
  final int synchronizationFailureCount;
  final bool canRetryRejectedReadings;
  final List<SimulatorRejectedReadingResponse> rejectedReadings;

  factory SimulatorGatewayHealthResponse.fromJson(Map<String, dynamic> json) {
    final rawRejected = json['rejectedReadings'];
    if (rawRejected != null && rawRejected is! List) {
      throw const FormatException(
        'Invalid rejectedReadings in simulator response',
      );
    }
    final canRetry = json['canRetryRejectedReadings'];
    if (canRetry != null && canRetry is! bool) {
      throw const FormatException(
        'Invalid canRetryRejectedReadings in simulator response',
      );
    }
    return SimulatorGatewayHealthResponse(
      collarId: _requiredInt(json, 'collarId'),
      farmId: _requiredInt(json, 'farmId'),
      gatewayMode: _requiredString(json, 'gatewayMode'),
      gatewayType: _optionalString(json, 'gatewayType'),
      gatewayId: _optionalString(json, 'gatewayId'),
      gatewayName: _optionalString(json, 'gatewayName'),
      connectivityState:
          _optionalString(json, 'connectivityState') ?? 'UNKNOWN',
      connectedCollarCount: _optionalInt(json, 'connectedCollarCount') ?? 0,
      lastReportedAt: _optionalDateTime(json, 'lastReportedAt'),
      queuedTelemetryCount: _requiredInt(json, 'queuedTelemetryCount'),
      rejectedTelemetryCount: _requiredInt(json, 'rejectedTelemetryCount'),
      oldestPendingAt: _optionalDateTime(json, 'oldestPendingAt'),
      lastSuccessfulSyncAt: _optionalDateTime(json, 'lastSuccessfulSyncAt'),
      gatewayPendingTelemetryCount:
          _optionalInt(json, 'gatewayPendingTelemetryCount') ??
          _requiredInt(json, 'queuedTelemetryCount'),
      gatewayRejectedTelemetryCount:
          _optionalInt(json, 'gatewayRejectedTelemetryCount') ??
          _requiredInt(json, 'rejectedTelemetryCount'),
      gatewayOldestPendingAt: _optionalDateTime(json, 'gatewayOldestPendingAt'),
      gatewayLastSuccessfulSyncAt: _optionalDateTime(
        json,
        'gatewayLastSuccessfulSyncAt',
      ),
      gatewayLocalEventCount: _optionalInt(json, 'gatewayLocalEventCount') ?? 0,
      synchronizationFailureCount:
          _optionalInt(json, 'synchronizationFailureCount') ?? 0,
      canRetryRejectedReadings: canRetry as bool? ?? false,
      rejectedReadings: List.unmodifiable(
        (rawRejected as List? ?? const <dynamic>[]).map((item) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException(
              'Invalid item in rejectedReadings simulator response',
            );
          }
          return SimulatorRejectedReadingResponse.fromJson(item);
        }),
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'collarId': collarId,
    'farmId': farmId,
    'gatewayMode': gatewayMode,
    'gatewayType': gatewayType,
    'gatewayId': gatewayId,
    'gatewayName': gatewayName,
    'connectivityState': connectivityState,
    'connectedCollarCount': connectedCollarCount,
    'lastReportedAt': _optionalDateTimeToJson(lastReportedAt),
    'queuedTelemetryCount': queuedTelemetryCount,
    'rejectedTelemetryCount': rejectedTelemetryCount,
    'oldestPendingAt': _optionalDateTimeToJson(oldestPendingAt),
    'lastSuccessfulSyncAt': _optionalDateTimeToJson(lastSuccessfulSyncAt),
    'gatewayPendingTelemetryCount': gatewayPendingTelemetryCount,
    'gatewayRejectedTelemetryCount': gatewayRejectedTelemetryCount,
    'gatewayOldestPendingAt': _optionalDateTimeToJson(gatewayOldestPendingAt),
    'gatewayLastSuccessfulSyncAt': _optionalDateTimeToJson(
      gatewayLastSuccessfulSyncAt,
    ),
    'gatewayLocalEventCount': gatewayLocalEventCount,
    'synchronizationFailureCount': synchronizationFailureCount,
    'canRetryRejectedReadings': canRetryRejectedReadings,
    'rejectedReadings': rejectedReadings
        .map((item) => item.toJson())
        .toList(growable: false),
  };
}

class SimulatorRejectedReadingResponse {
  const SimulatorRejectedReadingResponse({
    required this.collarId,
    required this.eventUuid,
    required this.reasonCode,
    required this.status,
    required this.lastReportedAt,
  });

  final int collarId;
  final String eventUuid;
  final String reasonCode;
  final String status;
  final DateTime lastReportedAt;

  factory SimulatorRejectedReadingResponse.fromJson(Map<String, dynamic> json) {
    return SimulatorRejectedReadingResponse(
      collarId: _requiredInt(json, 'collarId'),
      eventUuid: _requiredString(json, 'eventUuid'),
      reasonCode: _requiredString(json, 'reasonCode'),
      status: _requiredString(json, 'status'),
      lastReportedAt: _requiredDateTime(json, 'lastReportedAt'),
    );
  }

  Map<String, Object?> toJson() => {
    'collarId': collarId,
    'eventUuid': eventUuid,
    'reasonCode': reasonCode,
    'status': status,
    'lastReportedAt': _dateTimeToJson(lastReportedAt),
  };
}

class SimulatorRetryCommandResponse {
  const SimulatorRetryCommandResponse({
    required this.commandId,
    required this.eventUuid,
    required this.status,
    required this.requestedAt,
  });

  final String commandId;
  final String eventUuid;
  final String status;
  final DateTime? requestedAt;

  factory SimulatorRetryCommandResponse.fromJson(Map<String, dynamic> json) {
    return SimulatorRetryCommandResponse(
      commandId: _requiredString(json, 'commandId'),
      eventUuid: _requiredString(json, 'eventUuid'),
      status: _requiredString(json, 'status'),
      requestedAt: _optionalDateTime(json, 'requestedAt'),
    );
  }
}

class MonitoringPageResponse<T> {
  MonitoringPageResponse({
    required List<T> content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.first,
    required this.last,
  }) : content = List.unmodifiable(content);

  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final bool first;
  final bool last;

  factory MonitoringPageResponse.fromJson(
    Map<String, dynamic> json, {
    required T Function(Map<String, dynamic>) itemFromJson,
  }) {
    final rawContent = json['content'];
    final first = json['first'];
    final last = json['last'];
    if (rawContent is! List || first is! bool || last is! bool) {
      throw const FormatException('Invalid monitoring page response');
    }

    return MonitoringPageResponse<T>(
      content: rawContent
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Invalid item in monitoring page');
            }
            return itemFromJson(item);
          })
          .toList(growable: false),
      page: _requiredInt(json, 'page'),
      size: _requiredInt(json, 'size'),
      totalElements: _requiredInt(json, 'totalElements'),
      totalPages: _requiredInt(json, 'totalPages'),
      first: first,
      last: last,
    );
  }

  Map<String, Object?> toJson({
    required Map<String, Object?> Function(T) itemToJson,
  }) => {
    'content': content.map(itemToJson).toList(growable: false),
    'page': page,
    'size': size,
    'totalElements': totalElements,
    'totalPages': totalPages,
    'first': first,
    'last': last,
  };
}

typedef TelemetryHistoryResponse =
    MonitoringPageResponse<TelemetryReadingResponse>;

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value != null && value is! String) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return value as String?;
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num || !value.isFinite || value % 1 != 0) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return value.toInt();
}

int? _optionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! num || !value.isFinite || value % 1 != 0) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return value.toInt();
}

double? _optionalDouble(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! num || !value.isFinite) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return value.toDouble();
}

DateTime _requiredDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  final parsed = value is String ? DateTime.tryParse(value) : null;
  if (parsed == null) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return parsed.toUtc();
}

DateTime? _optionalDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  final parsed = value is String ? DateTime.tryParse(value) : null;
  if (parsed == null) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return parsed.toUtc();
}

DateTime? _optionalDateOnly(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    throw FormatException('Invalid $key in monitoring response');
  }
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  if (parsed == null || _dateOnlyToJson(parsed) != value) {
    throw FormatException('Invalid $key in monitoring response');
  }
  return parsed;
}

String _dateTimeToJson(DateTime value) => value.toUtc().toIso8601String();

String? _optionalDateTimeToJson(DateTime? value) =>
    value == null ? null : _dateTimeToJson(value);

String? _optionalDateOnlyToJson(DateTime? value) =>
    value == null ? null : _dateOnlyToJson(value);

String _dateOnlyToJson(DateTime value) {
  final date = value.toUtc();
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
