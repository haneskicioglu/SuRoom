class CampusEvent {
  final String name;
  final DateTime date;
  final String beginTime;
  final String endTime;
  final String buildingCode;
  final String roomCode;
  final String contactName;

  CampusEvent({
    required this.name,
    required this.date,
    required this.beginTime,
    required this.endTime,
    required this.buildingCode,
    required this.roomCode,
    required this.contactName,
  });

  /// "FENS G032"
  String get roomName => '$buildingCode $roomCode';

  factory CampusEvent.fromJson(Map<String, dynamic> json) {
    return CampusEvent(
      name: json['name'] ?? '',
      date: DateTime.tryParse(json['date'] ?? '') ?? DateTime.now(),
      beginTime: json['begin_time'] ?? '',
      endTime: json['end_time'] ?? '',
      buildingCode: json['building_code'] ?? '',
      roomCode: json['room_code'] ?? '',
      contactName: json['contact_name'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'date': date.toIso8601String(),
      'begin_time': beginTime,
      'end_time': endTime,
      'building_code': buildingCode,
      'room_code': roomCode,
      'contact_name': contactName,
    };
  }
}