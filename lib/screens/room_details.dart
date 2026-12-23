import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_colors.dart';
import '../theme_controller.dart';

import '../models/room.dart';
import '../models/room_availability.dart';
import '../models/schedule.dart';

import '../services/room_service.dart';

import '../providers/user_provider.dart';
import '../providers/room_provider.dart';
import '../providers/schedule_provider.dart';

import 'claim_form.dart';


bool get _d => ThemeController.isDark.value;

Color get _headerBg =>
    _d ? const Color(0xFF395E67) : AppColors.teal;

Color get _freeBg =>
    _d ? const Color(0xFF39564A) : AppColors.teal;

Color get _unknownBg =>
    _d ? const Color(0xFF2A2A2A) : AppColors.dark;

Color get _eventBg => const Color(0xFFFC8D83);

Color get _classBg =>
    _d ? const Color(0xFFBC50B2) : const Color(0xFFED76BB);

Color get _examBg =>
    _d ? const Color(0xFF6B42C5) : const Color(0xFFAD88FF);

Color get _previewBg =>
    _d ? const Color(0xFF2A453A) : AppColors.cream;

Color get _slotFreeBg =>
    _d ? const Color(0xFF395E67) : AppColors.teal;

Color get _claimBg =>
    _d ? AppColors.darkYellow : const Color(0xFF8B7B4E);

Color get _claimText =>
    _d ? AppColors.onCard : Colors.white;

Color get _claimTextSoft =>
    _d
        ? AppColors.onCard.withValues(alpha: 0.85)
        : Colors.white70;


String _roomName(Room room) {
  return '${room.building} ${room.code}';
}

int _nowMinutes() {
  final now = DateTime.now();

  return now.hour * 60 + now.minute;
}

String _fmtMin(int minutes) {
  final hours = (minutes ~/ 60).toString().padLeft(2, '0');
  final mins = (minutes % 60).toString().padLeft(2, '0');

  return '$hours:$mins';
}

String _hm(String? time) {
  if (time == null) return '';

  return time.length >= 5
      ? time.substring(0, 5)
      : time;
}

String _claimTime(String? value) {
  if (value == null) return '';

  final milliseconds = int.tryParse(value);

  final time = milliseconds != null
      ? DateTime.fromMillisecondsSinceEpoch(milliseconds)
      : DateTime.tryParse(value)?.toLocal();

  if (time == null) return value;

  return '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';
}

int? _floorOf(String roomCode) {
  if (roomCode.isEmpty) return null;

  final c = roomCode[0].toUpperCase();

  if (c == 'G') return 0;
  if (c == 'L') return -1;

  return int.tryParse(c);
}

String _eventTitle(Schedule schedule) {
  return schedule.event_name.isNotEmpty
      ? schedule.event_name
      : '${schedule.course_code} '
              '${schedule.course_title}'
          .trim();
}

bool _isExam(Schedule schedule) {
  final name = schedule.event_name.toLowerCase();

  return name.contains('exam') ||
      name.contains('midterm') ||
      name.contains('final') ||
      name.contains('quiz');
}


Future<Room> _fetchRoom(Room room) async {
  return RoomService.fetchRoomDetail(
    room.building,
    room.code,
  );
}


class AvailabilityCard extends StatelessWidget {
  final RoomAvailability? availability;
  final bool loading;

  const AvailabilityCard({
    super.key,
    required this.availability,
    this.loading = false,
  });

  Widget _eventBox(
    Color color,
    List<Widget> lines,
  ) {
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

  Widget _bold(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.onCard,
      ),
    );
  }

  Widget _normal(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: AppColors.onCard,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Color color = _unknownBg;

    String titleText = loading
        ? 'Checking availability…'
        : 'Unknown Availability';

    String subtitleText = loading
        ? 'Loading the room schedule.'
        : 'We don\'t have information about '
            'this room\'s availability.';

    final List<Widget> eventContainer = [];

    final av = availability;

    if (!loading && av != null && av.isFree) {
      color = _freeBg;

      titleText = av.until != null
          ? 'Available until ${_hm(av.until)}'
          : 'Available for the rest of the day';

      subtitleText =
          'Please check the room yourself to confirm.';
    } else if (!loading && av != null) {
      color = _eventBg;

      final schedule = av.current;

      if (schedule == null) {
        titleText = 'Reserved';

        subtitleText = av.until != null
            ? 'This room is reserved until ${_hm(av.until)}.'
            : 'This room is reserved.';
      } else {
        if (schedule.type == 'course') {
          color = _classBg;

          titleText = 'Class in Progress';

          eventContainer.add(
            _eventBox(
              const Color(0xFFB63482),
              [
                _bold(_eventTitle(schedule)),

                if (schedule.instructors.isNotEmpty)
                  _normal(
                    'Instructed by '
                    '${schedule.instructors.join(', ')}',
                  ),
              ],
            ),
          );
        } else if (schedule.id == 'CLAIM') {
          color = _claimBg;

          titleText = 'Claimed';

          eventContainer.add(
            _eventBox(
              _claimBg,
              [
                _bold('This room is currently claimed.'),
              ],
            ),
          );
        } else if (_isExam(schedule)) {
          color = _examBg;

          titleText = 'Exam in Progress';

          eventContainer.add(
            _eventBox(
              const Color(0xFF532A7C),
              [
                _bold(_eventTitle(schedule)),

                if (schedule.contact_name.isNotEmpty)
                  _normal(
                    'Reserved by ${schedule.contact_name}',
                  ),
              ],
            ),
          );
        } else {
          titleText = 'Event in Progress';

          eventContainer.add(
            _eventBox(
              const Color(0xFFC33131),
              [
                _bold(_eventTitle(schedule)),

                if (schedule.contact_name.isNotEmpty)
                  _normal(
                    'Reserved by ${schedule.contact_name}',
                  ),
              ],
            ),
          );
        }

        subtitleText = av.until != null
            ? 'Next availability: ${_hm(av.until)}'
            : 'Currently unavailable.';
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
          Text(
            titleText,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.onCard,
            ),
          ),

          ...eventContainer,

          Text(
            subtitleText,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w400,
              color: AppColors.onCard,
            ),
          ),
        ],
      ),
    );
  }
}


class RoomDetails extends StatelessWidget {
  const RoomDetails({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;

    final Room? room =
        (args is Map && args['room'] is Room)
            ? args['room'] as Room
            : null;

    if (room == null) {
      return Scaffold(
        appBar: _roomAppBar(context),
        body: const Center(
          child: Text('Room not found'),
        ),
      );
    }

    final revision = context.select<UserProvider, int>(
      (provider) => provider.revision,
    );

    return _RoomDetailsBody(
      key: ValueKey((room.building, room.code)),
      initialRoom: room,
      revision: revision,
    );
  }
}


AppBar _roomAppBar(BuildContext context) {
  return AppBar(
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
      'Room Details',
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
}


class _RoomDetailsBody extends StatefulWidget {
  final Room initialRoom;
  final int revision;

  const _RoomDetailsBody({
    super.key,
    required this.initialRoom,
    required this.revision,
  });

  @override
  State<_RoomDetailsBody> createState() =>
      _RoomDetailsBodyState();
}

class _RoomDetailsBodyState
    extends State<_RoomDetailsBody> {
  late Future<Room> _room;

  DateTime _scheduleDate = DateTime.now();

  ScheduleProvider? _pendingProvider;
  VoidCallback? _pendingRefresh;

  @override
  void initState() {
    super.initState();

    _room = _fetchRoom(widget.initialRoom);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _loadSchedules();
    });
  }

  @override
  void didUpdateWidget(
    covariant _RoomDetailsBody oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.revision != widget.revision) {
      _room = _fetchRoom(widget.initialRoom);
      _scheduleDate = DateTime.now();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        _refreshSchedules();
      });
    }
  }

  @override
  void dispose() {
    _removePendingRefresh();

    super.dispose();
  }


  Future<void> _loadSchedules() async {
    if (!mounted) return;

    final room = widget.initialRoom;

    await context.read<ScheduleProvider>().loadSchedules(
      buildingCode: room.building,
      roomCode: room.code,
      date: _scheduleDate,
    );
  }


  void _removePendingRefresh() {
    final provider = _pendingProvider;
    final listener = _pendingRefresh;

    if (provider != null && listener != null) {
      provider.removeListener(listener);
    }

    _pendingProvider = null;
    _pendingRefresh = null;
  }


  Future<void> _refreshSchedules() async {
    if (!mounted) return;

    final room = widget.initialRoom;
    final provider = context.read<ScheduleProvider>();
    final date = _scheduleDate;

    _removePendingRefresh();

    if (provider.isLoading(
      room.building,
      room.code,
      date,
    )) {
      void listener() {
        if (!mounted) return;

        if (provider.isLoading(
          room.building,
          room.code,
          date,
        )) {
          return;
        }

        _removePendingRefresh();

        Future.microtask(() {
          if (mounted) {
            _refreshSchedules();
          }
        });
      }

      _pendingProvider = provider;
      _pendingRefresh = listener;

      provider.addListener(listener);

      return;
    }

    await provider.refreshSchedules(
      buildingCode: room.building,
      roomCode: room.code,
      date: date,
    );
  }


  Future<void> _reload() async {
    if (!mounted) return;

    final room = widget.initialRoom;

    setState(() {
      _scheduleDate = DateTime.now();
      _room = _fetchRoom(room);
    });

    final currentRoomRequest = _room;

    await Future.wait<void>([
      _refreshSchedules(),
      currentRoomRequest.then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
        },
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final initialRoom = widget.initialRoom;

    final scheduleProvider =
        context.watch<ScheduleProvider>();

    final schedules = scheduleProvider.getSchedules(
      initialRoom.building,
      initialRoom.code,
      _scheduleDate,
    );

    final scheduleLoading = scheduleProvider.isLoading(
      initialRoom.building,
      initialRoom.code,
      _scheduleDate,
    );

    final scheduleError = scheduleProvider.getError(
      initialRoom.building,
      initialRoom.code,
      _scheduleDate,
    );

    final hasScheduleData = scheduleProvider.hasData(
      initialRoom.building,
      initialRoom.code,
      _scheduleDate,
    );

    final loading = scheduleLoading ||
        (!hasScheduleData && scheduleError == null);

    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: _roomAppBar(context),

      body: FutureBuilder<Room>(
        future: _room,

        builder: (context, roomSnap) {
          if (roomSnap.hasError &&
              roomSnap.connectionState ==
                  ConnectionState.done) {
            return Center(
              child: TextButton.icon(
                onPressed: _reload,
                icon: Icon(
                  Icons.refresh,
                  color: AppColors.teal,
                ),
                label: Text(
                  'Could not load room. Retry',
                  style: TextStyle(
                    color: AppColors.teal,
                  ),
                ),
              ),
            );
          }

          final room =
              roomSnap.data ?? widget.initialRoom;

          final roomLoading =
              roomSnap.connectionState !=
                  ConnectionState.done;

          RoomAvailability? availability;

          if (hasScheduleData &&
              !loading &&
              scheduleError == null) {
            final now = _nowMinutes();

            availability = RoomAvailability.compute(
              schedules,
              _scheduleDate,
              now,
              now + 1,
            );
          }

          return RefreshIndicator(
            onRefresh: _reload,
            color: AppColors.teal,

            child: ListView(
              physics:
                  const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                24,
              ),

              children: [
                _header(context, room),

                const SizedBox(height: 10),

                _location(room),

                const SizedBox(height: 10),

                if (!roomLoading && room.isClaimed)
                  _ClaimStatusCard(
                    room: room,
                  )
                else
                  AvailabilityCard(
                    availability: availability,
                    loading: loading || roomLoading,
                  ),

                const SizedBox(height: 10),

                if (scheduleError != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius:
                          BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Schedule could not be loaded.',
                          style: TextStyle(
                            fontSize: 16,
                            color: AppColors.dark,
                          ),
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
                            ),
                          ),
                        ),
                      ],
                    ),
                  )

                else
                  _RoomAvailabilityPreview(
                    room: room,
                    schedules: schedules,
                    loading: loading,
                    date: _scheduleDate,
                  ),

                const SizedBox(height: 10),

                if (!roomLoading &&
                    !loading &&
                    scheduleError == null &&
                    availability != null &&
                    availability.isFree &&
                    !room.isClaimed)
                  _claimBox(
                    context,
                    room,
                    availability,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }


  Widget _header(
    BuildContext context,
    Room room,
  ) {
    final List<RoomAttribute> columnOne = [
      RoomAttribute(
        name: '${room.capacity} Seats',
        icon: const RoomAttributeIcon(
          svg: 'assets/icons/people.svg',
        ),
      ),
    ];

    final List<RoomAttribute> columnTwo = [];

    bool firstColumn = false;

    for (final attribute in room.attributes) {
      if (AttributeTags.attributeWidgets
          .containsKey(attribute)) {
        final attr =
            AttributeTags.attributeWidgets[attribute]!;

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
      padding: const EdgeInsets.fromLTRB(
        20,
        20,
        20,
        22,
      ),

      decoration: BoxDecoration(
        color: _headerBg,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            room.category,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: AppColors.onCard,
            ),
          ),

          Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _roomName(room),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: AppColors.onCard,
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              CustomButton(
                text: '360°',
                onPressed: () {
                  Navigator.pushNamed(
                    context,
                    '/tour_screen',
                    arguments: {
                      'url': room.tourURL,
                      'title': _roomName(room),
                    },
                  );
                },
                fontSize: 18,
              ),
            ],
          ),

          Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: columnOne,
                ),
              ),

              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: columnTwo,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }


  Widget _location(Room room) {
    final floor = _floorOf(room.code);

    final locationText = floor == null
        ? room.building
        : '${room.building}\n${AllFloors.get(floor)}';

    return Container(
      padding: const EdgeInsets.fromLTRB(
        20,
        8,
        20,
        8,
      ),

      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.location_on_outlined,
            size: 24,
            color: AppColors.teal,
          ),

          const SizedBox(width: 5),

          Expanded(
            child: Text(
              locationText,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.dark,
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _claimBox(
    BuildContext context,
    Room room,
    RoomAvailability availability,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        20,
        8,
        20,
        8,
      ),

      decoration: BoxDecoration(
        color: AppColors.darkYellow,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            'In this room? Claim it!',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.onCard,
            ),
          ),

          Text(
            'If you are currently in this room, '
            'you can claim it to let other students '
            'know that it is occupied.',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.onCard,
            ),
          ),

          CustomButton(
            text: 'Claim This Room',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ClaimRoomPage(
                    room: room,
                    freeUntil: availability.until,
                  ),
                ),
              );
            },
            fontSize: 18,
          ),
        ],
      ),
    );
  }
}


class _ClaimStatusCard extends StatefulWidget {
  final Room room;

  const _ClaimStatusCard({
    required this.room,
  });

  @override
  State<_ClaimStatusCard> createState() =>
      _ClaimStatusCardState();
}

class _ClaimStatusCardState
    extends State<_ClaimStatusCard> {
  bool _sending = false;

  bool get _mine => widget.room.isMyClaim;

  Future<void> _release() async {
    if (_sending) return;

    setState(() {
      _sending = true;
    });

    final messenger = ScaffoldMessenger.of(context);

    final userProvider = context.read<UserProvider>();

    final roomProvider = context.read<RoomProvider>();

    try {
      final error = await userProvider.release();

      if (error == null) {
        if (messenger.mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Room released'),
            ),
          );
        }

        await roomProvider.refreshAfterClaimChange();
      } else {
        if (messenger.mounted) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(error),
            ),
          );
        }
      }
    } catch (e) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Could not update room: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final until = widget.room.until;

    final String title;
    final String subtitle;

    if (_mine) {
      title = 'This room is claimed by you';

      subtitle = until != null
          ? 'Yours until ${_claimTime(until)}'
          : 'Yours for the rest of the day';
    } else {
      title = until != null
          ? 'Claimed until ${_claimTime(until)}'
          : 'Claimed';

      subtitle = until != null
          ? 'This room is likely occupied '
              'by another student.'
          : 'This room is likely occupied '
              'by another student until further notice.';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(
        20,
        8,
        20,
        8,
      ),

      decoration: BoxDecoration(
        color: _claimBg,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: _claimText,
            ),
          ),

          Text(
            subtitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: _claimText,
            ),
          ),

          if (_mine)
            CustomButton(
              text: _sending
                  ? 'Releasing…'
                  : 'Release Room',
              onPressed: _sending ? null : _release,
              fontSize: 18,
            )
          else ...[
            const SizedBox(height: 16),

            Text(
              'Please check the room yourself to confirm',
              style: TextStyle(
                fontSize: 15,
                color: _claimTextSoft,
              ),
            ),
          ],
        ],
      ),
    );
  }
}


class _RoomAvailabilityPreview extends StatelessWidget {
  final Room room;
  final List<Schedule> schedules;
  final bool loading;
  final DateTime date;

  const _RoomAvailabilityPreview({
    required this.room,
    required this.schedules,
    required this.loading,
    required this.date,
  });

  static const _dayStart = 8 * 60;
  static const _dayEnd = 22 * 60;

  static const _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const _months = [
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


  void _openSchedule(BuildContext context) {
    Navigator.pushNamed(
      context,
      '/room_schedule',
      arguments: {
        'id': _roomName(room),
        'room': room,
      },
    );
  }


  List<(String, String, bool)> _slots() {
    final bookings = <(int, int, Schedule)>[];

    for (final schedule in RoomAvailability.onDate(
      schedules,
      date,
    )) {
      final begin = RoomAvailability.minutes(
        schedule.begin_time,
      );

      final end = RoomAvailability.minutes(
        schedule.end_time,
      );

      if (begin != null &&
          end != null &&
          end > begin) {
        bookings.add((begin, end, schedule));
      }
    }

    bookings.sort(
      (a, b) => a.$1.compareTo(b.$1),
    );

    final rows = <(int, int, String, bool)>[];

    var cursor = _dayStart;

    for (final (begin, end, schedule) in bookings) {
      if (end <= _dayStart ||
          begin >= _dayEnd) {
        continue;
      }

      final startTime =
          begin < _dayStart ? _dayStart : begin;

      final endTime =
          end > _dayEnd ? _dayEnd : end;

      if (startTime - cursor > 10) {
        rows.add((
          cursor,
          startTime,
          'Available',
          true,
        ));
      }

      final label = schedule.type == 'course'
          ? 'Lecture'
          : schedule.id == 'CLAIM'
              ? 'Claimed'
              : 'Reserved';

      rows.add((
        startTime,
        endTime,
        label,
        false,
      ));

      if (endTime > cursor) {
        cursor = endTime;
      }
    }

    if (_dayEnd - cursor > 10) {
      rows.add((
        cursor,
        _dayEnd,
        'Available',
        true,
      ));
    }

    final now = _nowMinutes();

    return rows
        .where((row) => row.$2 > now)
        .take(3)
        .map(
          (row) => (
            '${_fmtMin(row.$1)} – ${_fmtMin(row.$2)}',
            row.$3,
            row.$4,
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final dateText =
        '${_weekdays[date.weekday - 1]}, '
        '${date.day} '
        '${_months[date.month - 1]} '
        '${date.year}';

    final slots = loading
        ? <(String, String, bool)>[]
        : _slots();

    return Material(
      color: _previewBg,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: () => _openSchedule(context),

        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            20,
            18,
            20,
            18,
          ),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                'Room availability',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      dateText,
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.grey,
                      ),
                    ),
                  ),

                  TextButton(
                    onPressed: () =>
                        _openSchedule(context),

                    child: Text(
                      'View day →',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.teal,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 4),

              if (loading)
                Text(
                  'Loading…',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.grey,
                  ),
                )
              else if (slots.isEmpty)
                Text(
                  'No more slots today.',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.grey,
                  ),
                ),

              Column(
                children: slots.map((slot) {
                  final (time, label, available) =
                      slot;

                  return Container(
                    margin: const EdgeInsets.only(
                      bottom: 6,
                    ),

                    padding:
                        const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),

                    decoration: BoxDecoration(
                      color: available
                          ? _slotFreeBg
                          : Colors.transparent,
                      borderRadius:
                          BorderRadius.circular(6),
                    ),

                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            time,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight:
                                  FontWeight.w500,
                              color: available
                                  ? AppColors.onCard
                                  : AppColors.dark,
                            ),
                          ),
                        ),

                        if (available)
                          Padding(
                            padding:
                                const EdgeInsets.only(
                              right: 8,
                            ),
                            child: Icon(
                              Icons.check,
                              size: 18,
                              color: AppColors.lime,
                            ),
                          ),

                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: available
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: available
                                ? AppColors.onCard
                                : AppColors.grey,
                          ),
                        ),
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

