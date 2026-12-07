import 'schedule.dart';

class Room {
  final String building;
  final String code;
  final String description;
  final String category;
  final double efficiency;
  final int capacity;
  final List<String> attributes;
  final dynamic location;
  final dynamic aliases;
  final String tourURL;
  final String availability;
  final dynamic currentEvent;
  final String? until;
  final List<Schedule> schedule;

  Room({
    required this.building,
    required this.code,
    required this.description,
    required this.category,
    required this.efficiency,
    required this.capacity,
    required this.attributes,
    this.location,
    this.aliases,
    required this.tourURL,
    required this.availability,
    this.currentEvent,
    this.until,
    required this.schedule,
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      building: json['building'] ?? '',
      code: json['code'] ?? '',
      description: json['description'] ?? '',
      category: json['category'] ?? '',
      efficiency: (json['efficiency'] as num?)?.toDouble() ?? 0,
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      attributes: (json['attributes'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      location: json['location'],
      aliases: json['aliases'],
      tourURL: json['tourURL'] ?? '',
      availability: json['availability'] ?? '',
      currentEvent: json['currentEvent'],
      until: json['until']?.toString(),
      schedule: (json['schedule'] as List? ?? [])
          .map((e) => Schedule.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'building': building,
      'code': code,
      'description': description,
      'category': category,
      'efficiency': efficiency,
      'capacity': capacity,
      'attributes': attributes,
      'location': location,
      'aliases': aliases,
      'tourURL': tourURL,
      'availability': availability,
      'currentEvent': currentEvent,
      'until': until,
      'schedule': schedule.map((e) => e.toJson()).toList(),
    };
  }
}