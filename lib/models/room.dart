class Room {
  final String building;
  final String building_name;
  final String code;
  final String description;
  final String category;
  final int capacity;
  final double efficiency;
  final List<String> attributes;
  final String availability;
  final String until;
  final dynamic currentEvent;

  Room({
    required this.building,
    required this.building_name,
    required this.code,
    required this.description,
    required this.category,
    required this.capacity,
    required this.efficiency,
    required this.attributes,
    required this.availability,
    required this.until,
    this.currentEvent,
  });


  factory Room.fromJson(Map<String, dynamic> json,
      {List<String> aliases = const []}) {
    return Room(
      building: json['building'] ?? '',
      building_name: json['building_name'] ?? '',
      code: json['code'] ?? '',
      description: json['description'] ?? '',
      category: json['category'] ?? '',
      capacity: json['capacity'] ?? 0,
      efficiency: (json['efficiency'] ?? 0).toDouble(),
      attributes: List<String>.from(json['attributes'] ?? []),
      availability: json['availability'] ?? '',
      until: json['until'] ?? '',
      currentEvent: json['currentEvent'] ?? null
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'building': building,
      'code': code,
      'description': description,
      'category': category,
      'capacity': capacity,
      'efficiency': efficiency,
      'attributes': attributes,
      'availability': availability,
      'until': until,
      'currentEvent': currentEvent,
    };
  }
}