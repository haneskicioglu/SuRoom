import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../models/room.dart';
import '../models/room_availability.dart';
import '../models/schedule.dart';
import '../services/schedule_service.dart';
import 'claim_form.dart';

String _roomName(Room r) => '${r.building} ${r.code}';

int _nowMinutes() {
  final n = DateTime.now();
  return n.hour * 60 + n.minute;
}

String _fmtMin(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

String _hm(String? t) =>
    t == null ? '' : (t.length >= 5 ? t.substring(0, 5) : t);

int? _floorOf(String roomCode) {
  if (roomCode.isEmpty) return null;
  final c = roomCode[0].toUpperCase();
  if (c == 'G') return 0;
  if (c == 'L') return -1;
  return int.tryParse(c);
}

String _eventTitle(Schedule s) => s.event_name.isNotEmpty
    ? s.event_name
    : '${s.course_code} ${s.course_title}'.trim();


bool _isExam(Schedule s) {
  final n = s.event_name.toLowerCase();
  return n.contains('exam') ||
      n.contains('midterm') ||
      n.contains('final') ||
      n.contains('quiz');
}

class AvailabilityCard extends StatelessWidget {
  final RoomAvailability? availability;
  final bool loading;

  const AvailabilityCard(
      {super.key, required this.availability, this.loading = false});

  Widget _eventBox(Color color, List<Widget> lines) {
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 2, 5, 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: lines,
      ),
    );
  }

  Widget _bold(String t) => Text(t,
      style: const TextStyle(
          fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.cream));

  Widget _normal(String t) => Text(t,
      style: const TextStyle(
          fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.cream));

  @override
  Widget build(BuildContext context) {
    Color color = AppColors.dark;
    String titleText =
    loading ? 'Checking availability…' : 'Unknown Availability';
    String subtitleText = loading
        ? 'Loading the room schedule.'
        : 'We don\'t have information about this room\'s availability.';
    final List<Widget> eventContainer = [];

    final av = availability;
    if (av != null && av.isFree) {
      color = AppColors.teal;
      titleText = av.until != null
          ? 'Available until ${_hm(av.until)}'
          : 'Available for the rest of the day';
      subtitleText = 'Please check the room yourself to confirm.';
    } else if (av != null) {
      color = AppColors.red;
      final s = av.current;
      if (s == null) {
        titleText = 'Reserved';
        subtitleText = 'This room is reserved until ${_hm(av.until)}.';
      } else {
        if (s.type == 'course') {
          titleText = 'Class in Progress';
          eventContainer.add(_eventBox(AppColors.brightGreen, [
            _bold(_eventTitle(s)),
            if (s.instructors.isNotEmpty)
              _normal('Instructed by ${s.instructors.join(', ')}'),
          ]));
        } else if (_isExam(s)) {
          titleText = 'Exam in Progress';
          eventContainer.add(_eventBox(AppColors.darkRed, [
            _bold(_eventTitle(s)),
            if (s.contact_name.isNotEmpty)
              _normal('Reserved by ${s.contact_name}'),
          ]));
        } else {
          titleText = 'Event in Progress';
          eventContainer.add(_eventBox(AppColors.blurple, [
            _bold(_eventTitle(s)),
            if (s.contact_name.isNotEmpty)
              _normal('Reserved by ${s.contact_name}'),
          ]));
        }
        subtitleText = 'Next availability: ${_hm(av.until)}';
      }
    }

    return Container(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titleText,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.cream)),
              ...eventContainer,
              Text(subtitleText,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w400,
                      color: AppColors.cream)),
            ]));
  }
}

class RoomDetails extends StatelessWidget {
  const RoomDetails({super.key});

  @override
  Widget build(BuildContext context) {
    final AppBar myBar = AppBar(
      toolbarHeight: 80,
      backgroundColor: AppColors.blue_background,
      surfaceTintColor: AppColors.blue_background,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: AppColors.blue_background,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      title: Text(
        'Room Details',
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: AppColors.dark,
        ),
      ),
      leading: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new,
                color: AppColors.dark, size: 22),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );

    final args = ModalRoute.of(context)?.settings.arguments;
    final Room? room =
    (args is Map && args['room'] is Room) ? args['room'] as Room : null;
    if (room == null) {
      return Scaffold(
        appBar: myBar,
        body: Center(child: Text('Room not found')),
      );
    }

    final List<RoomAttribute> columnOne = [];
    final List<RoomAttribute> columnTwo = [];
    bool firstColumn = false;

    columnOne.add(RoomAttribute(
        name: "${room.capacity} Seats",
        icon: RoomAttributeIcon(svg: "assets/icons/people.svg")));
    for (var attribute in room.attributes) {
      if (AttributeTags.attributeWidgets.containsKey(attribute)) {
        final attr = AttributeTags.attributeWidgets[attribute]!;
        if (firstColumn) {
          columnOne.add(attr);
          firstColumn = false;
        } else {
          columnTwo.add(attr);
          firstColumn = true;
        }
      }
    }

    final floor = _floorOf(room.code);
    final locationText = floor == null
        ? room.building
        : '${room.building}\n${AllFloors.get(floor)}';

    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: myBar,
      body: FutureBuilder<List<Schedule>>(
        future: ScheduleService.fetchSchedules(
          buildingCode: room.building,
          roomCode: room.code,
          date: DateTime.now(),
        ),
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final schedules = snap.data;

          RoomAvailability? av;
          if (schedules != null) {
            final now = _nowMinutes();
            av = RoomAvailability.compute(
                schedules, DateTime.now(), now, now + 1);
          }

          final List<Container> extraDetails = [];
          if (av != null && av.isFree) {
            extraDetails.add(Container(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                decoration: BoxDecoration(
                  color: AppColors.darkYellow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('In this room? Claim it!',
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.cream)),
                      Text(
                          'If you are currently in this room, you can claim it to let other students know that it is occupied.',
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: AppColors.cream)),
                      CustomButton(
                          text: 'Claim This Room',
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ClaimRoomPage(
                                  room: room, freeUntil: av?.until),
                            ),
                          ),
                          fontSize: 18),
                    ])));
          }

          return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                  decoration: BoxDecoration(
                    color: AppColors.teal,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(room.category,
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                color: AppColors.cream)),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_roomName(room),
                                  style: const TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.cream)),
                              CustomButton(text: "360°", onPressed: () {
                                Navigator.pushNamed(context, '/tour_screen', arguments: {
                                  'url': room.tourURL,
                                  'title': _roomName(room),
                                });
                              }, fontSize: 18)
                            ]),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                      children: columnOne)),
                              Expanded(
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                      children: columnTwo))
                            ]),
                      ]),
                ),
                SizedBox(height: 10),
                Container(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(Icons.location_on_outlined,
                              size: 24, color: AppColors.teal),
                          SizedBox(width: 5),
                          Expanded(
                            child: Text(locationText,
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.dark)),
                          )
                        ])),
                SizedBox(height: 10),
                AvailabilityCard(availability: av, loading: loading),
                SizedBox(height: 10),
                _RoomAvailabilityPreview(
                  room: room,
                  schedules: schedules ?? const [],
                  loading: loading,
                ),
                SizedBox(height: 10),
                ...extraDetails
              ]);
        },
      ),
    );
  }
}

class _RoomAvailabilityPreview extends StatelessWidget {
  final Room room;
  final List<Schedule> schedules;
  final bool loading;

  const _RoomAvailabilityPreview({
    required this.room,
    required this.schedules,
    required this.loading,
  });

  static const _dayStart = 8 * 60; // 08:00
  static const _dayEnd = 22 * 60; // 22:00
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  void _openSchedule(BuildContext context) {
    Navigator.pushNamed(context, '/room_schedule',
        arguments: {'id': _roomName(room), 'room': room});
  }

  List<(String, String, bool)> _slots() {
    final bookings = <(int, int, Schedule)>[];
    for (final s in RoomAvailability.onDate(schedules, DateTime.now())) {
      final b = RoomAvailability.minutes(s.begin_time);
      final e = RoomAvailability.minutes(s.end_time);
      if (b != null && e != null) bookings.add((b, e, s));
    }
    bookings.sort((a, b) => a.$1.compareTo(b.$1));

    final rows = <(int, int, String, bool)>[];
    var cursor = _dayStart;
    for (final (b, e, s) in bookings) {
      if (b - cursor > 10) rows.add((cursor, b, 'Available', true));
      rows.add((b, e, s.type == 'course' ? 'Lecture' : 'Reserved', false));
      if (e > cursor) cursor = e;
    }
    if (_dayEnd - cursor > 10) rows.add((cursor, _dayEnd, 'Available', true));

    final now = _nowMinutes();
    return rows
        .where((r) => r.$2 > now)
        .take(3)
        .map((r) => ('${_fmtMin(r.$1)} – ${_fmtMin(r.$2)}', r.$3, r.$4))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final dateText =
        '${_weekdays[today.weekday - 1]}, ${today.day} ${_months[today.month - 1]} ${today.year}';
    final slots = loading ? <(String, String, bool)>[] : _slots();

    return Material(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openSchedule(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Room availability',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark)),
              Row(
                children: [
                  Expanded(
                    child: Text(dateText,
                        style: const TextStyle(
                            fontSize: 15, color: AppColors.grey)),
                  ),
                  TextButton(
                    onPressed: () => _openSchedule(context),
                    child: const Text('View day →',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.teal)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (loading)
                const Text('Loading…',
                    style: TextStyle(fontSize: 16, color: AppColors.grey))
              else if (slots.isEmpty)
                const Text('No more slots today.',
                    style: TextStyle(fontSize: 16, color: AppColors.grey)),
              Column(
                children: slots.map((slot) {
                  final (time, label, available) = slot;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: available ? AppColors.teal : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(time,
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: available
                                      ? AppColors.cream
                                      : AppColors.dark)),
                        ),
                        if (available)
                          const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Icon(Icons.check,
                                size: 18, color: AppColors.lime),
                          ),
                        Text(label,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: available
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: available
                                    ? AppColors.cream
                                    : AppColors.grey)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}