import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../models/room.dart';
import '../models/room_availability.dart';
import '../models/schedule.dart';
import '../services/schedule_service.dart';

class RoomScheduleScreen extends StatefulWidget {
  const RoomScheduleScreen({super.key});

  @override
  State<RoomScheduleScreen> createState() => _RoomScheduleScreenState();
}

class _RoomScheduleScreenState extends State<RoomScheduleScreen> {
  DateTime _selectedDate = DateTime.now();

  static const _dayStart = 8 * 60; // 08:00
  static const _dayEnd = 22 * 60; // 22:00

  Future<List<Schedule>>? _future;
  Room? _room;

  void _load() {
    final room = _room;
    if (room == null) return;
    _future = ScheduleService.fetchSchedules(
      buildingCode: room.building,
      roomCode: room.code,
      date: _selectedDate,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final args = ModalRoute.of(context)?.settings.arguments;
    final room =
    (args is Map && args['room'] is Room) ? args['room'] as Room : null;
    if (room != null && _future == null) {
      _room = room;
      _load();
    }
  }

  String get _formattedDate {
    const days = [
      'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
    ];

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${days[_selectedDate.weekday - 1]}, '
        '${_selectedDate.day} '
        '${months[_selectedDate.month - 1]} '
        '${_selectedDate.year}';
  }

  void _changeDate(int days) {
    setState(() {
      _selectedDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day + days,
      );
      _load();
    });
  }

  static String _fmt(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  static String _duration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m min';
    final hours = h == 1 ? '1 hour' : '$h hours';
    return m == 0 ? hours : '$hours $m min';
  }

  List<(String, String, String, String, String)> _rows(List<Schedule> all) {
    final bookings = <(int, int, Schedule)>[];
    for (final s in RoomAvailability.onDate(all, _selectedDate)) {
      final b = RoomAvailability.minutes(s.begin_time);
      final e = RoomAvailability.minutes(s.end_time);
      if (b != null && e != null) bookings.add((b, e, s));
    }
    bookings.sort((a, b) => a.$1.compareTo(b.$1));

    final rows = <(String, String, String, String, String)>[];
    var cursor = _dayStart;

    void addFree(int from, int to) {
      if (to - from <= 10) return;
      rows.add((
      _fmt(from),
      _fmt(to),
      'Available',
      '${_duration(to - from)} · Open for reservation',
      'AVAILABLE',
      ));
    }

    for (final (b, e, s) in bookings) {
      if (b > cursor) addFree(cursor, b);
      if (s.type == 'course') {
        final details = [
          s.course_title,
          s.instructors.join(', '),
        ].where((t) => t.isNotEmpty).join(' · ');
        rows.add((
        _fmt(b),
        _fmt(e),
        '${s.course_code} · Lecture',
        details.isEmpty ? 'Official · Scheduled class' : details,
        'CLASS',
        ));
      } else {
        final details = [
          'Official · Event',
          s.contact_name,
        ].where((t) => t.isNotEmpty).join(' · ');
        rows.add((
        _fmt(b),
        _fmt(e),
        s.event_name.isNotEmpty ? s.event_name : 'Reserved',
        details,
        'EVENT',
        ));
      }
      if (e > cursor) cursor = e;
    }
    if (cursor < _dayEnd) addFree(cursor, _dayEnd);
    return rows;
  }

  Widget _message(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 16,
          color: AppColors.dark,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;

    final appBar = AppBar(
      toolbarHeight: 80,
      backgroundColor: AppColors.blue_background,
      surfaceTintColor: AppColors.blue_background,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: AppColors.blue_background,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      title: const Text(
        'Room Schedule',
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: AppColors.dark,
        ),
      ),
      leading: IconButton(
        icon: const Icon(
          Icons.arrow_back_ios_new,
          color: AppColors.dark,
          size: 22,
        ),
        onPressed: () => Navigator.pop(context),
      ),
    );

    if (room == null) {
      return Scaffold(
        backgroundColor: AppColors.blue_background,
        appBar: appBar,
        body: const Center(
          child: Text(
            'Room not found',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.dark,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: appBar,
      body: SafeArea(
        top: false,
        child: FutureBuilder<List<Schedule>>(
          future: _future,
          builder: (context, snap) {
            final loading = snap.connectionState != ConnectionState.done;
            final rows = snap.hasData
                ? _rows(snap.data!)
                : const <(String, String, String, String, String)>[];

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Material(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      Navigator.pushReplacementNamed(
                        context,
                        '/room-details',
                        arguments: {'room': room},
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${room.building} ${room.code}',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: AppColors.cream,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Room information →',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFFDDF983),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.only(left: 12),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formattedDate,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.dark,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Previous day',
                        onPressed: () => _changeDate(-1),
                        icon: const Icon(
                          Icons.chevron_left,
                          color: AppColors.teal,
                          size: 20,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next day',
                        onPressed: () => _changeDate(1),
                        icon: const Icon(
                          Icons.chevron_right,
                          color: AppColors.teal,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Daily schedule',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.dark,
                      ),
                    ),
                    Text(
                      '${rows.length} time slots',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.teal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (loading)
                  _message('Loading schedule…')
                else if (snap.hasError)
                  _message('Schedule could not be loaded.')
                else if (rows.isEmpty)
                    _message('No schedule data for this date.')
                  else
                    ...rows.map((item) {
                      final (start, end, title, description, type) = item;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ScheduleRow(
                          start: start,
                          end: end,
                          title: title,
                          description: description,
                          type: type,
                        ),
                      );
                    }),
                const SizedBox(height: 16),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 18,
                      color: AppColors.teal,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Student reservations are visible to all students.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppColors.teal,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.start,
    required this.end,
    required this.title,
    required this.description,
    required this.type,
  });

  final String start;
  final String end;
  final String title;
  final String description;
  final String type;

  @override
  Widget build(BuildContext context) {
    Color backgroundColor = AppColors.cream;
    Color titleColor = AppColors.dark;
    Color descriptionColor = AppColors.dark;

    switch (type) {
      case 'AVAILABLE':
        titleColor = AppColors.teal;
        descriptionColor = AppColors.teal;
        break;
      case 'EVENT':
        backgroundColor = const Color(0xFFDDF983);
        break;
      case 'BUSY':
        backgroundColor = AppColors.teal;
        titleColor = AppColors.cream;
        descriptionColor = AppColors.cream;
        break;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  start,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  end,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.teal,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.3,
                    color: descriptionColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}