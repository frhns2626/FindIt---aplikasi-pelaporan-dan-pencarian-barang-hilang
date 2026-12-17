class LocationModel {
  final int id;
  final String name;
  final String? campusZone;

  LocationModel({
    required this.id,
    required this.name,
    this.campusZone,
  });

  factory LocationModel.fromJson(Map<String, dynamic> json) {
    return LocationModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      campusZone: json['campus_zone'],
    );
  }
}
