import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_colors.dart';
import '../theme_controller.dart';
import '../models/room.dart';
import '../models/room_availability.dart';
import '../models/schedule.dart';
import '../providers/schedule_provider.dart';

bool get _d => ThemeController.isDark.value;

Color get _headerBg =>
    _d ? const Color(0xFF395E67) : AppColors.teal;

Color get _headerLink =>
    _d ? const Color(0xFFE1F497) : const Color(0xFFDDF983);

Color get _endTime =>
    _d ? Colors.white70 : AppColors.teal;

Color get _footerText =>
    _d ? Colors.white : AppColors.teal;

Color get _availableBg =>
    _d ? const Color(0xFF39564A) : AppColors.cream;

Color get _availableDesc =>
    _d ? Colors.white : AppColors.teal;

Color get _eventBg =>
    _d ? const Color(0xFFF2FEC3) : const Color(0xFFDDF983);

Color get _eventText =>
    _d ? AppColors.onLime : AppColors.dark;

Color get _claimText =>
    _d ? AppColors.onLime : Colors.white;

Color get _busyBg =>
    _d ? const Color(0xFFFFD39F) : AppColors.teal;

class RoomScheduleScreen extends StatefulWidget {
  const RoomScheduleScreen({super.key});

  @override
  State<RoomScheduleScreen> createState() =>
      _RoomScheduleScreenState();
}

class _RoomScheduleScreenState extends State<RoomScheduleScreen> {
  DateTime _selectedDate = DateTime.now();

  static const _dayStart = 8 * 60;
  static const _dayEnd = 22 * 60;

  Room? _room;

  Future<void> _loadSchedules() async {
    final room = _room;

    if (room == null || !mounted) return;

    await context.read<ScheduleProvider>().loadSchedules(
      buildingCode: room.building,
      roomCode: room.code,
      date: _selectedDate,
    );
  }

  Future<void> _refreshSchedules() async {
    final room = _room;

    if (room == null || !mounted) return;

    await context.read<ScheduleProvider>().refreshSchedules(
      buildingCode: room.building,
      roomCode: room.code,
      date: _selectedDate,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final args = ModalRoute.of(context)?.settings.arguments;

    final room = (args is Map && args['room'] is Room)
        ? args['room'] as Room
        : null;

    if (room != null &&
        (_room == null ||
            _room!.building != room.building ||
            _room!.code != room.code)) {
      _room = room;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadSchedules();
        }
      });
    }
  }

  String get _formattedDate {
    const days = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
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
    });

    _loadSchedules();
  }

  static String _fmt(int minutes) {
    final hours = (minutes ~/ 60).toString().padLeft(2, '0');
    final mins = (minutes % 60).toString().padLeft(2, '0');

    return '$hours:$mins';
  }

  static String _duration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;

    if (h == 0) return '$m min';

    final hours = h == 1 ? '1 hour' : '$h hours';

    return m == 0 ? hours : '$hours $m min';
  }

  List<(String, String, String, String, String)> _rows(
    List<Schedule> all,
  ) {
    final bookings = <(int, int, Schedule)>[];

    for (final s in RoomAvailability.onDate(
      all,
      _selectedDate,
    )) {
      final b = RoomAvailability.minutes(s.begin_time);
      final e = RoomAvailability.minutes(s.end_time);

      if (b != null && e != null && e > b) {
        bookings.add((b, e, s));
      }
    }

    bookings.sort(
      (a, b) => a.$1.compareTo(b.$1),
    );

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
      if (e <= _dayStart || b >= _dayEnd) continue;

      final start = b < _dayStart ? _dayStart : b;
      final end = e > _dayEnd ? _dayEnd : e;

      if (start > cursor) {
        addFree(cursor, start);
      }

      if (s.type == 'course') {
        final details = [
          s.course_title,
          s.instructors.join(', '),
        ].where((t) => t.isNotEmpty).join(' · ');

        rows.add((
          _fmt(start),
          _fmt(end),
          '${s.course_code} · Lecture',
          details.isEmpty
              ? 'Official · Scheduled class'
              : details,
          'CLASS',
        ));
      }

      else if (s.id == 'CLAIM') {
        final details = s.contact_name.isNotEmpty
            ? 'Claimed by ${s.contact_name}'
            : 'Claimed room';

        rows.add((
          _fmt(start),
          _fmt(end),
          s.event_name.isNotEmpty
              ? s.event_name
              : 'Claim',
          details,
          'CLAIM',
        ));
      }

      else {
        final details = [
          'Official · Event',
          s.contact_name,
        ].where((t) => t.isNotEmpty).join(' · ');

        rows.add((
          _fmt(start),
          _fmt(end),
          s.event_name.isNotEmpty
              ? s.event_name
              : 'Reserved',
          details,
          'EVENT',
        ));
      }

      if (end > cursor) {
        cursor = end;
      }
    }

    if (cursor < _dayEnd) {
      addFree(cursor, _dayEnd);
    }

    return rows;
  }

  Widget _message(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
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
        statusBarIconBrightness:
            _d ? Brightness.light : Brightness.dark,
        statusBarBrightness:
            _d ? Brightness.dark : Brightness.light,
      ),
      title: Text(
        'Room Schedule',
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: AppColors.dark,
        ),
      ),
      leading: IconButton(
        icon: Icon(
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
        body: Center(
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

    final provider = context.watch<ScheduleProvider>();

    final schedules = provider.getSchedules(
      room.building,
      room.code,
      _selectedDate,
    );

    final loading = provider.isLoading(
      room.building,
      room.code,
      _selectedDate,
    );

    final error = provider.getError(
      room.building,
      room.code,
      _selectedDate,
    );

    final hasData = provider.hasData(
      room.building,
      room.code,
      _selectedDate,
    );

    final rows = hasData
        ? _rows(schedules)
        : const <(String, String, String, String, String)>[];

    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: appBar,
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _refreshSchedules,
          color: AppColors.teal,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              16,
              0,
              16,
              24,
            ),
            children: [
              Material(
                color: _headerBg,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.pop(context),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      16,
                      20,
                      16,
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${room.building} ${room.code}',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onCard,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Room information →',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: _headerLink,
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
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.dark,
                        ),
                      ),
                    ),

                    IconButton(
                      tooltip: 'Previous day',
                      onPressed: () => _changeDate(-1),
                      icon: Icon(
                        Icons.chevron_left,
                        color: AppColors.teal,
                        size: 20,
                      ),
                    ),

                    IconButton(
                      tooltip: 'Next day',
                      onPressed: () => _changeDate(1),
                      icon: Icon(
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
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Daily schedule',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),

                  Text(
                    '${rows.length} time slots',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.teal,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              if (loading || (!hasData && error == null))
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                  ),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.teal,
                    ),
                  ),
                )

              else if (error != null)
                Column(
                  children: [
                    _message(
                      'Schedule could not be loaded.',
                    ),
                    TextButton.icon(
                      onPressed: _refreshSchedules,
                      icon: Icon(
                        Icons.refresh,
                        color: AppColors.teal,
                      ),
                      label: Text(
                        'Try Again',
                        style: TextStyle(
                          color: AppColors.teal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                )

              else if (rows.isEmpty)
                _message(
                  'No schedule data for this date.',
                )

              else
                ...rows.map((item) {
                  final (
                    start,
                    end,
                    title,
                    description,
                    type,
                  ) = item;

                  return Padding(
                    padding: const EdgeInsets.only(
                      bottom: 10,
                    ),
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

              Row(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.people_outline,
                    size: 18,
                    color: AppColors.teal,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      'Student reservations are visible '
                      'to all students.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: _footerText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
        backgroundColor = _availableBg;
        titleColor = AppColors.teal;
        descriptionColor = _availableDesc;
        break;

      case 'EVENT':
        backgroundColor = _eventBg;
        titleColor = _eventText;
        descriptionColor = _eventText;
        break;

      case 'CLAIM':
        backgroundColor = _busyBg;
        titleColor = _claimText;
        descriptionColor = _claimText;
        break;

      case 'CLASS':
        backgroundColor = AppColors.cream;
        titleColor = AppColors.dark;
        descriptionColor = AppColors.dark;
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
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.dark,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  end,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: _endTime,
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
