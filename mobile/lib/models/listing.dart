DateTime? readDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  try {
    final dynamic converted = (value as dynamic).toDate();
    if (converted is DateTime) return converted;
  } catch (_) {}
  return DateTime.tryParse(value.toString());
}

double readDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int readInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

class AiImageResult {
  const AiImageResult({
    this.url,
    this.label = 'original',
    this.genuineProb,
    this.stockOrReusedProb,
    this.duplicateOf,
    this.similarity = 0,
    this.phashMatch = false,
    this.reasons = const [],
  });

  final String? url;
  final String label;
  final double? genuineProb;
  final double? stockOrReusedProb;
  final String? duplicateOf;
  final double similarity;
  final bool phashMatch;
  final List<String> reasons;

  bool get isOriginal => label == 'original';

  factory AiImageResult.fromMap(Map<String, dynamic> data) {
    return AiImageResult(
      url: data['url']?.toString(),
      label: (data['label'] ?? 'original').toString(),
      genuineProb: data['genuineProb'] == null ? null : readDouble(data['genuineProb']),
      stockOrReusedProb: data['stockOrReusedProb'] == null ? null : readDouble(data['stockOrReusedProb']),
      duplicateOf: data['duplicateOf']?.toString(),
      similarity: readDouble(data['similarity']),
      phashMatch: data['phashMatch'] == true,
      reasons: (data['reasons'] as List<dynamic>? ?? const []).map((item) => item.toString()).toList(),
    );
  }
}

class AiAnalysis {
  const AiAnalysis({
    this.status = 'pending',
    this.fraudScore = 0,
    this.fraudLabel = 'analyzing',
    this.duplicateOf,
    this.duplicateSimilarity = 0,
    this.reasons = const [],
    this.mode = 'bootstrap',
    this.modelVersion = '',
    this.analyzedAt,
    this.error,
    this.images = const [],
  });

  final String status;
  final double fraudScore;
  final String fraudLabel;
  final String? duplicateOf;
  final double duplicateSimilarity;
  final List<String> reasons;
  final String mode;
  final String modelVersion;
  final DateTime? analyzedAt;
  final String? error;
  final List<AiImageResult> images;

  bool get isDone => status == 'done';
  bool get isError => status == 'error';
  bool get isPending => status == 'pending';
  bool get isTrained => mode == 'trained';

  factory AiAnalysis.fromMap(Map<String, dynamic> data) {
    return AiAnalysis(
      status: (data['status'] ?? (data['fraudLabel'] != null ? 'done' : 'pending')).toString(),
      fraudScore: readDouble(data['fraudScore']),
      fraudLabel: (data['fraudLabel'] ?? 'analyzing').toString(),
      duplicateOf: data['duplicateOf']?.toString(),
      duplicateSimilarity: readDouble(data['duplicateSimilarity']),
      reasons: (data['reasons'] as List<dynamic>? ?? const []).map((item) => item.toString()).toList(),
      mode: (data['mode'] ?? 'bootstrap').toString(),
      modelVersion: (data['modelVersion'] ?? '').toString(),
      analyzedAt: readDate(data['analyzedAt']),
      error: data['error']?.toString(),
      images: (data['images'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => AiImageResult.fromMap(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }
}

class Listing {
  const Listing({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.description,
    required this.price,
    required this.areaSqft,
    required this.roomType,
    required this.genderRule,
    required this.city,
    required this.address,
    required this.lat,
    required this.lng,
    required this.images,
    this.facilities = const [],
    this.status = 'active',
    this.universityId = 'ug-gujrat',
    this.distanceToUniversityKm = 0,
    this.viewCount = 0,
    this.enquiryCount = 0,
    this.ownerName = '',
    this.ownerPhone = '',
    this.ownerVerificationStatus = 'pending',
    this.ai,
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final String title;
  final String description;
  final double price;
  final double areaSqft;
  final String roomType;
  final String genderRule;
  final String city;
  final String address;
  final double lat;
  final double lng;
  final List<String> images;
  final List<String> facilities;
  final String status;
  final String universityId;
  final double distanceToUniversityKm;
  final int viewCount;
  final int enquiryCount;
  final String ownerName;
  final String ownerPhone;
  final String ownerVerificationStatus;
  final AiAnalysis? ai;
  final DateTime? createdAt;

  bool get isActive => status == 'active';

  factory Listing.fromMap(String id, Map<String, dynamic> data) {
    final location = data['location'] is Map ? Map<String, dynamic>.from(data['location'] as Map) : const <String, dynamic>{};
    return Listing(
      id: id,
      ownerId: (data['ownerId'] ?? '').toString(),
      title: (data['title'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      price: readDouble(data['price']),
      areaSqft: readDouble(data['areaSqft']),
      roomType: (data['roomType'] ?? 'single').toString(),
      genderRule: (data['genderRule'] ?? 'any').toString(),
      city: (data['city'] ?? '').toString(),
      address: (data['address'] ?? '').toString(),
      lat: readDouble(location['lat']),
      lng: readDouble(location['lng']),
      images: (data['images'] as List<dynamic>? ?? const []).map((item) => item.toString()).toList(),
      facilities: (data['facilities'] as List<dynamic>? ?? const []).map((item) => item.toString()).toList(),
      status: (data['status'] ?? 'active').toString(),
      universityId: (data['universityId'] ?? 'ug-gujrat').toString(),
      distanceToUniversityKm: readDouble(data['distanceToUniversityKm']),
      viewCount: readInt(data['viewCount']),
      enquiryCount: readInt(data['enquiryCount']),
      ownerName: (data['ownerName'] ?? '').toString(),
      ownerPhone: (data['ownerPhone'] ?? '').toString(),
      ownerVerificationStatus: (data['ownerVerificationStatus'] ?? 'pending').toString(),
      ai: data['ai'] is Map ? AiAnalysis.fromMap(Map<String, dynamic>.from(data['ai'] as Map)) : null,
      createdAt: readDate(data['createdAt']),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'ownerId': ownerId,
      'ownerName': ownerName,
      'ownerPhone': ownerPhone,
      'ownerVerificationStatus': ownerVerificationStatus,
      'title': title.trim(),
      'description': description.trim(),
      'price': price,
      'areaSqft': areaSqft,
      'roomType': roomType,
      'genderRule': genderRule,
      'facilities': facilities,
      'city': city,
      'address': address.trim(),
      'location': {'lat': lat, 'lng': lng},
      'distanceToUniversityKm': distanceToUniversityKm,
      'universityId': universityId,
      'images': images,
      'status': status,
      'viewCount': 0,
      'enquiryCount': 0,
      'ai': null,
    };
  }
}
