class CampusEvent {
  final String id;
  final String building;
  final String roomcode;
  final int isCourse;
  final int isRepeat;
  final String startRepeat;
  final String endRepeat;
  final String repeatDays;
  final String startTime;
  final String endTime;
  final Map<String, dynamic>? courseInfo;
  final String eventName;
  final String occupier;
  final String? additionalInfo;
  final Map<String, dynamic>? club;
  final int clubEvent;

  CampusEvent({
    required this.id,
    required this.building,
    required this.roomcode,
    required this.isCourse,
    required this.isRepeat,
    required this.startRepeat,
    required this.endRepeat,
    required this.repeatDays,
    required this.startTime,
    required this.endTime,
    this.courseInfo,
    required this.eventName,
    required this.occupier,
    this.additionalInfo,
    this.club,
    required this.clubEvent,
  });

  factory CampusEvent.fromJson(Map<String, dynamic> json) {
    return CampusEvent(
      id: (json['id'] ?? '').toString(),
      building: json['building'] ?? '',
      roomcode: json['roomcode'] ?? '',
      isCourse: (json['isCourse'] as num?)?.toInt() ?? 0,
      isRepeat: (json['isRepeat'] as num?)?.toInt() ?? 0,
      startRepeat: json['startRepeat'] ?? '',
      endRepeat: json['endRepeat'] ?? '',
      repeatDays: json['repeatDays'] ?? '',
      startTime: json['startTime'] ?? '',
      endTime: json['endTime'] ?? '',
      courseInfo: json['courseInfo'] as Map<String, dynamic>?,
      eventName: json['eventName'] ?? '',
      occupier: json['occupier'] ?? '',
      additionalInfo: json['additionalInfo']?.toString(),
      club: json['club'] as Map<String, dynamic>?,
      clubEvent: (json['clubEvent'] as num?)?.toInt() ?? 0,
    );
  }

  static List<CampusEvent> listFromJson(List<dynamic> list) =>
      list
          .map((e) => CampusEvent.fromJson(e as Map<String, dynamic>))
          .toList();

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'building': building,
      'roomcode': roomcode,
      'isCourse': isCourse,
      'isRepeat': isRepeat,
      'startRepeat': startRepeat,
      'endRepeat': endRepeat,
      'repeatDays': repeatDays,
      'startTime': startTime,
      'endTime': endTime,
      'courseInfo': courseInfo,
      'eventName': eventName,
      'occupier': occupier,
      'additionalInfo': additionalInfo,
      'club': club,
      'clubEvent': clubEvent,
    };
  }
}

