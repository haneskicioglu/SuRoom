import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../app_colors.dart';
import '../theme_controller.dart';
import '../models/room.dart';
import '../models/room_availability.dart';
import '../models/schedule.dart';
import '../services/schedule_service.dart';
import 'claim_form.dart';

import 'package:provider/provider.dart';
import '../providers/claim_provider.dart';

const String _api = 'https://suroom.youcantdrop.com/api';

bool get _d => ThemeController.isDark.value;
Color get _headerBg => _d ? const Color(0xFF395E67) : AppColors.teal;
Color get _freeBg => _d ? const Color(0xFF39564A) : AppColors.teal;
Color get _unknownBg => _d ? const Color(0xFF2A2A2A) : AppColors.dark;
Color get _eventBg => const Color(0xFFFC8D83);
Color get _classBg => _d ? const Color(0xFFBC50B2) : const Color(0xFFED76BB);
Color get _examBg => _d ? const Color(0xFF6F49C4) : AppColors.red;
Color get _previewBg => _d ? const Color(0xFF2A453A) : AppColors.cream;
Color get _slotFreeBg => _d ? const Color(0xFF395E67) : AppColors.teal;
Color get _claimBg => _d ? AppColors.darkYellow : const Color(0xFF8B7B4E);
Color get _claimText => _d ? AppColors.onCard : Colors.white;
Color get _claimTextSoft =>
    _d ? AppColors.onCard.withValues(alpha: 0.85) : Colors.white70;

String _roomName(Room r) => '${r.building} ${r.code}';

int _nowMinutes() {
  final n = DateTime.now();
  return n.hour * 60 + n.minute;
}

String _fmtMin(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

String _hm(String? t) =>
    t == null ? '' : (t.length >= 5 ? t.substring(0, 5) : t);


String _claimTime(String? v) {
  if (v == null) return '';
  final ms = int.tryParse(v);
  final t = ms != null
      ? DateTime.fromMillisecondsSinceEpoch(ms)
      : DateTime.tryParse(v)?.toLocal();
  if (t == null) return v;
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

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

String _errorMessage(http.Response res) {
  try {
    final m = (jsonDecode(res.body)['e'] ?? '').toString();
    if (m.isNotEmpty) return m;
  } catch (_) {}
  return 'Error: ${res.statusCode}';
}


Future<Room> _fetchRoom(Room fallback) async {
  try {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final res = await http.get(
      Uri.parse(
          '$_api/room/${Uri.encodeComponent(fallback.building)}/${Uri.encodeComponent(fallback.code)}'),
      headers: {if (token != null) 'Authorization': token},
    );
    print('ROOM-API: status=${res.statusCode}');
    if (res.statusCode != 200) return fallback;
    final room = Room.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    print('ROOM: claimer=${room.claimer} until=${room.claimUntil} '
        'me=${FirebaseAuth.instance.currentUser?.email}');
    return room;
  } catch (e) {
    print('ROOM-API: error=$e');
    return fallback;
  }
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
      style: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.onCard));

  Widget _normal(String t) => Text(t,
      style: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.onCard));

  @override
  Widget build(BuildContext context) {
    Color color = _unknownBg;
    String titleText =
    loading ? 'Checking availability…' : 'Unknown Availability';
    String subtitleText = loading
        ? 'Loading the room schedule.'
        : 'We don\'t have information about this room\'s availability.';
    final List<Widget> eventContainer = [];

    final av = availability;
    if (av != null && av.isFree) {
      color = _freeBg;
      titleText = av.until != null
          ? 'Available until ${_hm(av.until)}'
          : 'Available for the rest of the day';
      subtitleText = 'Please check the room yourself to confirm.';
    } else if (av != null) {
      color = _eventBg;
      final s = av.current;
      if (s == null) {
        titleText = 'Reserved';
        subtitleText = 'This room is reserved until ${_hm(av.until)}.';
      } else {
        if (s.type == 'course') {
          color = _classBg;
          titleText = 'Class in Progress';
          eventContainer.add(_eventBox(const Color(0xFFB63482), [
            _bold(_eventTitle(s)),
            if (s.instructors.isNotEmpty)
              _normal('Instructed by ${s.instructors.join(', ')}'),
          ]));
        } else if (_isExam(s)) {
          color = _examBg;
          titleText = 'Exam in Progress';
          eventContainer.add(_eventBox(const Color(0xFF532A7C), [
            _bold(_eventTitle(s)),
            if (s.contact_name.isNotEmpty)
              _normal('Reserved by ${s.contact_name}'),
          ]));
        } else {
          titleText = 'Event in Progress';
          eventContainer.add(_eventBox(const Color(0xFFC33131), [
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
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.onCard)),
              ...eventContainer,
              Text(subtitleText,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w400,
                      color: AppColors.onCard)),
            ]));
  }
}

class RoomDetails extends StatelessWidget {
  const RoomDetails({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final Room? room =
    (args is Map && args['room'] is Room) ? args['room'] as Room : null;
    if (room == null) {
      return Scaffold(
        appBar: _roomAppBar(context),
        body: const Center(child: Text('Room not found')),
      );
    }
    return _RoomDetailsBody(initialRoom: room);
  }
}

AppBar _roomAppBar(BuildContext context) => AppBar(
  toolbarHeight: 80,
  backgroundColor: AppColors.blue_background,
  surfaceTintColor: AppColors.blue_background,
  systemOverlayStyle: SystemUiOverlayStyle(
    statusBarColor: AppColors.blue_background,
    statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
    statusBarBrightness: _d ? Brightness.dark : Brightness.light,
  ),
  title: Text(
    'Room Details',
    style: TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w700,
      color: AppColors.dark,
    ),
  ),
  leading: IconButton(
    icon: Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
    onPressed: () => Navigator.pop(context),
  ),
);

class _RoomDetailsBody extends StatefulWidget {
  final Room initialRoom;
  const _RoomDetailsBody({required this.initialRoom});

  @override
  State<_RoomDetailsBody> createState() => _RoomDetailsBodyState();
}

class _RoomDetailsBodyState extends State<_RoomDetailsBody> {
  late Future<Room> _room = _fetchRoom(widget.initialRoom);
  late Future<List<Schedule>> _schedules = ScheduleService.fetchSchedules(
    buildingCode: widget.initialRoom.building,
    roomCode: widget.initialRoom.code,
    date: DateTime.now(),
  );

  Future<void> _reload() async {
    final room = widget.initialRoom;
    final date = DateTime.now();

    await ScheduleService.clearRoomCache(
      buildingCode: room.building,
      roomCode: room.code,
      date: date,
    );
    if (!mounted) return;
    setState(() {
      _room = _fetchRoom(room);
      _schedules = ScheduleService.fetchSchedules(
        buildingCode: room.building,
        roomCode: room.code,
        date: date,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: _roomAppBar(context),
      body: FutureBuilder<Room>(
        future: _room,
        builder: (context, roomSnap) {
          final room = roomSnap.data ?? widget.initialRoom;
          final roomLoading = roomSnap.connectionState != ConnectionState.done;

          return FutureBuilder<List<Schedule>>(
            future: _schedules,
            builder: (context, snap) {
              final loading = snap.connectionState != ConnectionState.done;
              final schedules = snap.data;

              RoomAvailability? av;
              if (schedules != null) {
                final now = _nowMinutes();
                av = RoomAvailability.compute(
                    schedules, DateTime.now(), now, now + 1);
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  _header(context, room),
                  const SizedBox(height: 10),
                  _location(room),
                  const SizedBox(height: 10),
                  room.isClaimed
                      ? _ClaimStatusCard(room: room, onChanged: _reload)
                      : AvailabilityCard(
                      availability: av, loading: loading || roomLoading),
                  const SizedBox(height: 10),
                  _RoomAvailabilityPreview(
                    room: room,
                    schedules: schedules ?? const [],
                    loading: loading,
                  ),
                  const SizedBox(height: 10),
                  if (!roomLoading &&
                      av != null &&
                      av.isFree &&
                      !room.isClaimed)
                    _claimBox(context, room, av),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context, Room room) {
    final List<RoomAttribute> columnOne = [
      RoomAttribute(
          name: "${room.capacity} Seats",
          icon: const RoomAttributeIcon(svg: "assets/icons/people.svg")),
    ];
    final List<RoomAttribute> columnTwo = [];
    bool firstColumn = false;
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

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: BoxDecoration(
        color: _headerBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(room.category,
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.onCard)),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(_roomName(room),
              style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: AppColors.onCard)),
          CustomButton(
              text: "360°",
              onPressed: () {
                Navigator.pushNamed(context, '/tour_screen', arguments: {
                  'url': room.tourURL,
                  'title': _roomName(room),
                });
              },
              fontSize: 18)
        ]),
        Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: columnOne)),
              Expanded(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: columnTwo))
            ]),
      ]),
    );
  }

  Widget _location(Room room) {
    final floor = _floorOf(room.code);
    final locationText = floor == null
        ? room.building
        : '${room.building}\n${AllFloors.get(floor)}';
    return Container(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Icon(Icons.location_on_outlined, size: 24, color: AppColors.teal),
          const SizedBox(width: 5),
          Expanded(
            child: Text(locationText,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: AppColors.dark)),
          )
        ]));
  }

  Widget _claimBox(BuildContext context, Room room, RoomAvailability av) {
    return Container(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        decoration: BoxDecoration(
          color: AppColors.darkYellow,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('In this room? Claim it!',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.onCard)),
          Text(
              'If you are currently in this room, you can claim it to let other students know that it is occupied.',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.onCard)),
          CustomButton(
              text: 'Claim This Room',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ClaimRoomPage(room: room, freeUntil: av.until),
                ),
              ).then((ok) {
                if (ok == true) _reload();
              }),
              fontSize: 18),
        ]));
  }
}

class _ClaimStatusCard extends StatefulWidget {
  final Room room;
  final VoidCallback onChanged;
  const _ClaimStatusCard({required this.room, required this.onChanged});

  @override
  State<_ClaimStatusCard> createState() => _ClaimStatusCardState();
}

class _ClaimStatusCardState extends State<_ClaimStatusCard> {
  bool _sending = false;

  // Backend stores the claimer as the user's email
  bool get _mine =>
      widget.room.isMyClaim ||
          (widget.room.claimer != null &&
              widget.room.claimer == FirebaseAuth.instance.currentUser?.email);

  Future<void> _release() async {
    setState(() => _sending = true);
    final error = await context.read<ClaimProvider>().release();
    if (!mounted) return;
    setState(() => _sending = false);

    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Room released')),
      );
      widget.onChanged();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }


  Widget _info(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: value),
        ]),
        style: TextStyle(fontSize: 15, color: _claimText),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.room;
    final until = r.claimUntil;
    final String title;
    final String subtitle;
    if (_mine) {
      title = 'This room is claimed by you';
      subtitle = until != null
          ? 'Yours until ${_claimTime(until)}'
          : 'Yours for the rest of the day';
    } else {
      title = until != null ? 'Claimed until ${_claimTime(until)}' : 'Claimed';
      subtitle = until != null
          ? 'This room is likely occupied by another student.'
          : 'This room is likely occupied by another student until further notice.';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      decoration: BoxDecoration(
        color: _claimBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _claimText)),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: _claimText)),
          const SizedBox(height: 8),
          _info('Purpose', r.claimReason),
          if (!_mine) _info('Claimed by', r.claimer),
          _info('Claimed since',
              r.claimStart != null ? _claimTime(r.claimStart) : null),
          _info('Last check-in',
              r.claimLastConfirmed != null
                  ? _claimTime(r.claimLastConfirmed)
                  : null),
          const SizedBox(height: 8),
          if (_mine)
            CustomButton(
                text: _sending ? 'Releasing…' : 'Release Room',
                onPressed: _sending ? () {} : _release,
                fontSize: 18)
          else
            Text('Please check the room yourself to confirm',
                style: TextStyle(fontSize: 15, color: _claimTextSoft)),
        ],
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

  static const _dayStart = 8 * 60;
  static const _dayEnd = 22 * 60;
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
      color: _previewBg,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openSchedule(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Room availability',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark)),
              Row(
                children: [
                  Expanded(
                    child: Text(dateText,
                        style: TextStyle(fontSize: 15, color: AppColors.grey)),
                  ),
                  TextButton(
                    onPressed: () => _openSchedule(context),
                    child: Text('View day →',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.teal)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (loading)
                Text('Loading…',
                    style: TextStyle(fontSize: 16, color: AppColors.grey))
              else if (slots.isEmpty)
                Text('No more slots today.',
                    style: TextStyle(fontSize: 16, color: AppColors.grey)),
              Column(
                children: slots.map((slot) {
                  final (time, label, available) = slot;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: available ? _slotFreeBg : Colors.transparent,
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
                                      ? AppColors.onCard
                                      : AppColors.dark)),
                        ),
                        if (available)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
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
                                    ? AppColors.onCard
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