class Schedule {
  final String type;
  final String term;
  final String crn;
  final String start_date;
  final String end_date;
  final String begin_time;
  final String end_time;
  final String day_code;
  final String day;
  final String course_code;
  final String course_title;
  final List<String> instructors;
  final String event_name;
  final String contact_name;

  Schedule({
    required this.type,
    required this.term,
    required this.crn,
    required this.start_date,
    required this.end_date,
    required this.begin_time,
    required this.end_time,
    required this.day_code,
    required this.day,
    required this.course_code,
    required this.course_title,
    required this.instructors,
    required this.event_name,
    required this.contact_name,
  });

  factory Schedule.fromJson(Map<String, dynamic> json) {
    return Schedule(
      type: json['type'] ?? '',
      term: json['term'] ?? '',
      crn: json['crn'] ?? 0,
      start_date: json['start_date'] ?? '',
      end_date: json['end_date'] ?? '',
      begin_time: json['begin_time'] ?? '',
      end_time: json['end_time'] ?? '',
      day_code: json['day_code'] ?? '',
      day: json['day'] ?? '',
      course_code: json['course_code'] ?? '',
      course_title: json['course_title'] ?? '',
      instructors: (json['instructors'] as List? ?? [])
          .map((i) => i is Map ? (i['name'] ?? '').toString() : i.toString())
          .toList(),
      event_name: json['event_name'] ?? '',
      contact_name: json['contact_name'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'term': term,
      'crn': crn,
      'start_date': start_date,
      'end_date': end_date,
      'begin_time': begin_time,
      'end_time': end_time,
      'day_code': day_code,
      'day': day,
      'course_code': course_code,
      'course_title': course_title,
      'instructors': instructors,
      'event_name': event_name,
      'contact_name': contact_name,
    };
  }
}