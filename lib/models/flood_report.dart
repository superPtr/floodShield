class FloodReport {
  final String? id;
  final String userId;

  final String locationName;
  final String description;
  final String severity;

  final String? imageUrl;

  final double latitude;
  final double longitude;

  final int confirmCount;
  final int denyCount;

  final List<String> confirmedBy;
  final List<String> deniedBy;

  final DateTime? createdAt;

  FloodReport({
    this.id,
    required this.userId,
    required this.locationName,
    required this.description,
    required this.severity,
    this.imageUrl,
    required this.latitude,
    required this.longitude,
    this.confirmCount = 0,
    this.denyCount = 0,
    this.confirmedBy = const [],
    this.deniedBy = const [],
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'locationName': locationName,
      'description': description,
      'severity': severity,
      'imageUrl': imageUrl,
      'latitude': latitude,
      'longitude': longitude,
      'confirmCount': confirmCount,
      'denyCount': denyCount,
      'confirmedBy': confirmedBy,
      'deniedBy': deniedBy,
      'createdAt': createdAt,
    };
  }
}