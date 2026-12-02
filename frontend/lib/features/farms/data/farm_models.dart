class FarmRequest {
  const FarmRequest({
    required this.name,
    this.description,
    this.addressLine,
    this.locality,
    this.region,
    this.country,
  });

  final String name;
  final String? description;
  final String? addressLine;
  final String? locality;
  final String? region;
  final String? country;

  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    'addressLine': addressLine,
    'locality': locality,
    'region': region,
    'country': country,
  };
}

class FarmResponse {
  const FarmResponse({
    required this.id,
    required this.name,
    required this.description,
    required this.addressLine,
    required this.locality,
    required this.region,
    required this.country,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String? description;
  final String? addressLine;
  final String? locality;
  final String? region;
  final String? country;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory FarmResponse.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! num || name is! String || name.trim().isEmpty) {
      throw const FormatException('Invalid farm response');
    }

    return FarmResponse(
      id: id.toInt(),
      name: name,
      description: _optionalString(json, 'description'),
      addressLine: _optionalString(json, 'addressLine'),
      locality: _optionalString(json, 'locality'),
      region: _optionalString(json, 'region'),
      country: _optionalString(json, 'country'),
      createdAt: _optionalDateTime(json, 'createdAt'),
      updatedAt: _optionalDateTime(json, 'updatedAt'),
    );
  }
}

class FarmPageResponse {
  const FarmPageResponse({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.first,
    required this.last,
  });

  final List<FarmResponse> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final bool first;
  final bool last;

  factory FarmPageResponse.fromJson(Map<String, dynamic> json) {
    final content = json['content'];
    final page = json['page'];
    final size = json['size'];
    final totalElements = json['totalElements'];
    final totalPages = json['totalPages'];
    final first = json['first'];
    final last = json['last'];

    if (content is! List ||
        page is! num ||
        size is! num ||
        totalElements is! num ||
        totalPages is! num ||
        first is! bool ||
        last is! bool) {
      throw const FormatException('Invalid paginated farm response');
    }

    return FarmPageResponse(
      content: content
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Invalid farm in page response');
            }
            return FarmResponse.fromJson(item);
          })
          .toList(growable: false),
      page: page.toInt(),
      size: size.toInt(),
      totalElements: totalElements.toInt(),
      totalPages: totalPages.toInt(),
      first: first,
      last: last,
    );
  }
}

class FarmMemberResponse {
  const FarmMemberResponse({
    required this.farmId,
    required this.userId,
    required this.fullName,
    required this.role,
    required this.createdAt,
  });

  final int farmId;
  final int userId;
  final String fullName;
  final String role;
  final DateTime createdAt;

  factory FarmMemberResponse.fromJson(Map<String, dynamic> json) {
    final farmId = json['farmId'];
    final userId = json['userId'];
    final fullName = json['fullName'];
    final role = json['role'];
    final createdAt = json['createdAt'];
    final parsedCreatedAt = createdAt is String
        ? DateTime.tryParse(createdAt)
        : null;
    if (farmId is! num ||
        !farmId.isFinite ||
        farmId % 1 != 0 ||
        userId is! num ||
        !userId.isFinite ||
        userId % 1 != 0 ||
        fullName is! String ||
        role is! String ||
        parsedCreatedAt == null) {
      throw const FormatException('Invalid farm member response');
    }

    return FarmMemberResponse(
      farmId: farmId.toInt(),
      userId: userId.toInt(),
      fullName: fullName,
      role: role,
      createdAt: parsedCreatedAt.toUtc(),
    );
  }
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value != null && value is! String) {
    throw FormatException('Invalid $key in farm response');
  }
  return value as String?;
}

DateTime? _optionalDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('Invalid $key in farm response');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('Invalid $key in farm response');
  }
  return parsed;
}
