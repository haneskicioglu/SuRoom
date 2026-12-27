class Schedule {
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
  final bool currentlyHappening;
  final String? until;

  Schedule({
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
    this.currentlyHappening = false,
    this.until,
  });


  String get type => isCourse == 1 ? 'course' : 'event';
  String get event_name => eventName;
  String get begin_time => startTime;
  String get end_time => endTime;
  String get start_date => startRepeat;
  String get end_date => endRepeat;
  String get contact_name => occupier;
  String get course_code => (courseInfo?['course'] ?? '').toString();
  String get course_title => (courseInfo?['title'] ?? '').toString();
  List<String> get instructors =>
      (courseInfo?['instructors'] as List? ?? [])
          .map((e) => e.toString())
          .toList();

  bool get isExam {
    final name = event_name.toLowerCase();

    return name.contains('exam') ||
        name.contains('midterm') ||
        name.contains('final') ||
        name.contains('quiz');
  }

  factory Schedule.fromJson(Map<String, dynamic> json) {
    return Schedule(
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
      currentlyHappening: json['currentlyHappening'] ?? false,
      until: json['until']?.toString(),
    );
  }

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
      'currentlyHappening': currentlyHappening,
      'until': until,
    };
  }
}