import 'schedule.dart';

class Room {
  final String building_code;
  final String building_desc;
  final String room_code;
  final String room_desc;
  final String category;
  final int capacity;
  final double efficiency;
  final List<String> attributes;
  final List<Schedule> schedule;

  Room({
    required this.building_code,
    required this.building_desc,
    required this.room_code,
    required this.room_desc,
    required this.category,
    required this.capacity,
    required this.efficiency,
    required this.attributes,
    required this.schedule,
  });


  factory Room.fromJson(Map<String, dynamic> json,
      {List<Schedule> schedule = const []}) {
    return Room(
      building_code: json['building_code'] ?? '',
      building_desc: json['building_desc'] ?? '',
      room_code: json['room_code'] ?? '',
      room_desc: json['room_desc'] ?? '',
      category: json['category'] ?? '',
      capacity: json['capacity'] ?? 0,
      efficiency: (json['efficiency'] ?? 0).toDouble(),
      attributes: List<String>.from(json['attributes'] ?? []),
      schedule: schedule,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'building_code': building_code,
      'building_desc': building_desc,
      'room_code': room_code,
      'room_desc': room_desc,
      'category': category,
      'capacity': capacity,
      'efficiency': efficiency,
      'attributes': attributes,
      'schedule': schedule.map((s) => s.toJson()).toList(),
    };
  }
}