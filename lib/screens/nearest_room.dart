import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:SURoom/screens/room_details.dart';
import '../app_colors.dart';
import '../theme_controller.dart';
import '../models/room.dart';
import '../models/room_availability.dart';
import '../models/schedule.dart';
import '../services/room_service.dart';
import '../services/schedule_service.dart';

class FindRoomPage extends StatefulWidget {
  final VoidCallback? onBack;

  const FindRoomPage({super.key, this.onBack});

  @override
  State<FindRoomPage> createState() => _FindRoomPageState();
}

class _FindRoomPageState extends State<FindRoomPage> {
  static const _seatOptions = [1, 10, 20, 50];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _excludedBuildings = {'KCC', 'OUT', 'SUNUM', 'ALT', 'COA', 'SC'};
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];


  bool get _d => ThemeController.isDark.value;
  Color get _card => AppColors.cream;
  Color get _filterBg => _d ? const Color(0xFF39564A) : AppColors.cream;
  Color get _freeBar => _d ? AppColors.teal : AppColors.green;
  Color get _buttonText => _d ? AppColors.onLime : AppColors.dark;
  Color get _buttonBorder => _d ? AppColors.onLime : AppColors.teal;
  Color get _resetBg => _d ? const Color(0xFFA6B473) : AppColors.lime;


  DateTime date = DateTime.now();
  TimeOfDay start = const TimeOfDay(hour: 14, minute: 0);
  TimeOfDay end = const TimeOfDay(hour: 15, minute: 0);
  String building = 'Any building';
  int minSeats = 1;
  Set<String> facilities = {};
  bool ascending = true;

  String appliedBuilding = 'Any building';
  int appliedSeats = 1;
  Set<String> appliedFacilities = {};
  DateTime appliedDate = DateTime.now();
  TimeOfDay appliedStart = const TimeOfDay(hour: 14, minute: 0);
  TimeOfDay appliedEnd = const TimeOfDay(hour: 15, minute: 0);


  final Map<String, List<Schedule>?> schedules = {};
  final Set<String> loadingSchedules = {};

  List<Room> allRooms = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadRooms();
  }

  Future<void> loadRooms() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rooms = await RoomService.fetchRooms();
      if (!mounted) return;
      setState(() {
        allRooms = rooms
            .where((r) => !_excludedBuildings.contains(r.building))
            .toList();
        loading = false;
      });
      loadSchedules(filteredRooms);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  String roomName(Room r) => '${r.building} ${r.code}';

  String _key(Room r, DateTime d) =>
      '${roomName(r)} ${d.year}-${d.month}-${d.day}';

  String _hm(String? t) =>
      t == null ? '' : (t.length >= 5 ? t.substring(0, 5) : t);

  Future<void> loadSchedules(List<Room> rooms) async {
    final day = appliedDate;
    final todo = rooms
        .where((r) =>
    !schedules.containsKey(_key(r, day)) &&
        !loadingSchedules.contains(_key(r, day)))
        .toList();
    if (todo.isEmpty) return;
    setState(() => loadingSchedules.addAll(todo.map((r) => _key(r, day))));

    const batchSize = 4;
    for (var i = 0; i < todo.length; i += batchSize) {
      final batch = todo.skip(i).take(batchSize).toList();
      final results = await Future.wait(batch.map((r) async {
        try {
          return await ScheduleService.fetchSchedules(
            buildingCode: r.building,
            roomCode: r.code,
            date: day,
          );
        } catch (e) {
          print('SCHEDULE HATA ${roomName(r)}: $e');
          return null;
        }
      }));
      if (!mounted) return;
      setState(() {
        for (var j = 0; j < batch.length; j++) {
          schedules[_key(batch[j], day)] = results[j];
          loadingSchedules.remove(_key(batch[j], day));
        }
      });
    }
  }

  int _min(TimeOfDay t) => t.hour * 60 + t.minute;

  RoomAvailability? availabilityOf(Room r) {
    final list = schedules[_key(r, appliedDate)];
    if (list == null) return null;
    return RoomAvailability.compute(
        list, appliedDate, _min(appliedStart), _min(appliedEnd));
  }

  List<String> get buildingOptions {
    final list = allRooms.map((r) => r.building).toSet().toList()..sort();
    return ['Any building', ...list];
  }

  List<String> get facilityOptions {
    final set = <String>{};
    for (final r in allRooms) {
      set.addAll(r.attributes);
    }
    return set.toList()..sort();
  }

  List<Room> get filteredRooms {
    final result = allRooms.where((room) {
      final buildingMatch = appliedBuilding == 'Any building' ||
          room.building == appliedBuilding;
      final seatsMatch = room.capacity >= appliedSeats;
      final facilityMatch =
      room.attributes.toSet().containsAll(appliedFacilities);
      return buildingMatch && seatsMatch && facilityMatch;
    }).toList();

    result.sort((a, b) {
      final c = roomName(a).compareTo(roomName(b));
      return ascending ? c : -c;
    });
    return result;
  }

  void find() {
    setState(() {
      appliedBuilding = building;
      appliedSeats = minSeats;
      appliedFacilities = {...facilities};
      appliedDate = date;
      appliedStart = start;
      appliedEnd = end;
    });
    loadSchedules(filteredRooms);
  }

  void reset() {
    setState(() {
      date = DateTime.now();
      start = const TimeOfDay(hour: 14, minute: 0);
      end = const TimeOfDay(hour: 15, minute: 0);
      building = 'Any building';
      minSeats = 1;
      facilities = {};
      ascending = true;
      appliedBuilding = 'Any building';
      appliedSeats = 1;
      appliedFacilities = {};
      appliedDate = date;
      appliedStart = start;
      appliedEnd = end;
    });
    loadSchedules(filteredRooms);
  }

  Widget _pickerTheme(BuildContext context, Widget? child) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: _d
            ? ColorScheme.dark(
          primary: AppColors.teal,
          onPrimary: AppColors.onLime,
          surface: AppColors.cream,
          onSurface: AppColors.dark,
        )
            : ColorScheme.light(
          primary: AppColors.teal,
          onPrimary: AppColors.cream,
          surface: AppColors.cream,
          onSurface: AppColors.dark,
        ),
      ),
      child: child!,
    );
  }

  Future<void> pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      builder: _pickerTheme,
    );
    if (picked != null) setState(() => date = picked);
  }

  Future<void> pickTime() async {
    final s = await showTimePicker(
        context: context,
        initialTime: start,
        helpText: 'Start time',
        builder: _pickerTheme);
    if (s == null || !mounted) return;
    final e = await showTimePicker(
        context: context,
        initialTime: end,
        helpText: 'End time',
        builder: _pickerTheme);
    if (e == null) return;
    setState(() {
      start = s;
      end = e;
    });
  }

  void openFacilities() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _card,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Facilities',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: facilityOptions.map((f) {
                  final selected = facilities.contains(f);
                  return FilterChip(
                    avatar: AttributeTags.attributeIcons[f],
                    label: Text(f,
                        style: TextStyle(
                            color: selected && _d
                                ? AppColors.onLime
                                : AppColors.dark)),
                    backgroundColor: AppColors.cream,
                    selectedColor: AppColors.lime,
                    checkmarkColor: _d ? AppColors.onLime : AppColors.teal,
                    side: BorderSide(color: AppColors.teal),
                    selected: selected,
                    onSelected: (on) {
                      setState(() {
                        if (on) {
                          facilities.add(f);
                        } else {
                          facilities.remove(f);
                        }
                      });
                      setSheet(() {});
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String get dateText =>
      '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]}';

  @override
  Widget build(BuildContext context) {
    final rooms = filteredRooms;
    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: AppColors.blue_background,
        surfaceTintColor: AppColors.blue_background,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColors.blue_background,
          statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
          statusBarBrightness: _d ? Brightness.dark : Brightness.light,
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: AppColors.dark, size: 22),
          onPressed: () {
            if (widget.onBack != null) {
              widget.onBack!();
            } else {
              Navigator.maybePop(context);
            }
          },
        ),
        title: Text('Find the Nearest Room',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.dark)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          _filterCard(),
          const SizedBox(height: 12),
          _buttons(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                    loading
                        ? 'Loading rooms…'
                        : '${rooms.where((r) => availabilityOf(r)?.isFree == true).length} of ${rooms.length} rooms free',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark)),
              ),
              TextButton(
                onPressed: () => setState(() => ascending = !ascending),
                child: Text(ascending ? 'A → Z ↓' : 'Z → A ↑',
                    style: TextStyle(color: AppColors.teal)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                  child: CircularProgressIndicator(color: AppColors.teal)),
            )
          else if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Text('Rooms could not be loaded.\n$error',
                      style: TextStyle(color: AppColors.dark)),
                  TextButton(
                    onPressed: loadRooms,
                    child: Text('Try again',
                        style: TextStyle(color: AppColors.teal)),
                  ),
                ],
              ),
            )
          else if (rooms.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text('No rooms match these filters.',
                      style: TextStyle(color: AppColors.grey)),
                ),
              ),
          if (!loading && error == null) ...rooms.map(_roomCard),
          const SizedBox(height: 12),
          Text('Availability follows published room schedules.',
              style: TextStyle(fontSize: 13, color: AppColors.dark)),
        ],
      ),
    );
  }

  Widget _filterCard() {
    return Material(
      color: _filterBg,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.calendar_today_outlined,
                color: AppColors.teal),
            title: Text(dateText,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.dark)),
            trailing: Icon(Icons.expand_more, color: AppColors.dark),
            onTap: pickDate,
          ),
          Divider(
              height: 1,
              indent: 16,
              endIndent: 16,
              color: AppColors.blue_background),
          ListTile(
            leading: Icon(Icons.schedule, color: AppColors.teal),
            title: Text('${fmt(start)} – ${fmt(end)}',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.dark)),
            onTap: pickTime,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                PopupMenuButton<String>(
                  initialValue: building,
                  color: AppColors.cream,
                  onSelected: (v) => setState(() => building = v),
                  itemBuilder: (_) => buildingOptions
                      .map((b) => PopupMenuItem(
                      value: b,
                      child: Text(b,
                          style: TextStyle(color: AppColors.dark))))
                      .toList(),
                  child: _chipText(building),
                ),
                const SizedBox(width: 16),
                PopupMenuButton<int>(
                  initialValue: minSeats,
                  color: AppColors.cream,
                  onSelected: (v) => setState(() => minSeats = v),
                  itemBuilder: (_) => _seatOptions
                      .map((s) => PopupMenuItem(
                      value: s,
                      child: Text('$s+ seats',
                          style: TextStyle(color: AppColors.dark))))
                      .toList(),
                  child: _chipText('$minSeats+ seats'),
                ),
                const Spacer(),
                IconButton(
                  onPressed: openFacilities,
                  icon: Badge(
                    isLabelVisible: facilities.isNotEmpty,
                    backgroundColor: AppColors.teal,
                    textColor: _d ? AppColors.onLime : AppColors.cream,
                    label: Text('${facilities.length}'),
                    child: Icon(Icons.tune, color: AppColors.teal),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipText(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Text(text,
          style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _d ? Colors.white : AppColors.teal)),
    );
  }

  Widget _buttons() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 60,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: _buttonText,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: _buttonBorder),
                ),
              ),
              onPressed: find,
              child: const Text('Find',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 60,
          width: 60,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: _resetBg,
              padding: EdgeInsets.zero,
              side: BorderSide(color: _buttonBorder),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: reset,
            child: Icon(Icons.refresh, color: _buttonText),
          ),
        ),
      ],
    );
  }

  Widget _roomCard(Room room) {
    final icons = room.attributes
        .where(AttributeTags.attributeIcons.containsKey)
        .map((f) => AttributeTags.attributeIcons[f]!)
        .toList();
    final av = availabilityOf(room);
    final checking = loadingSchedules.contains(_key(room, appliedDate));

    String status;
    String? detail;
    Color bar;
    if (checking) {
      status = 'Checking availability…';
      bar = AppColors.grey;
    } else if (av == null) {
      status = 'Availability unknown';
      bar = AppColors.grey;
    } else if (av.isFree) {
      status = av.until != null
          ? 'Free until ${_hm(av.until)}'
          : 'Free for the rest of the day';
      bar = _freeBar;
    } else {
      final s = av.current!;
      status = 'Reserved until ${_hm(av.until)}';
      detail = s.eventName.isNotEmpty
          ? s.eventName
          : '${s.courseInfo?['course'] ?? ''} ${s.courseInfo?['title'] ?? ''}'
          .trim();
      bar = AppColors.dark;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: _card,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const RoomDetails(),
              settings: RouteSettings(arguments: {'room': room}),
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: bar, width: 4)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(roomName(room),
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: AppColors.dark)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 6,
                          children: icons,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right,
                        size: 32, color: AppColors.dark),
                  ],
                ),
                const SizedBox(height: 6),
                Text(status,
                    style: TextStyle(fontSize: 15, color: AppColors.teal)),
                if (detail != null && detail.isNotEmpty)
                  Text(detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: AppColors.dark)),
                Text('${room.building} · ${room.capacity} seats',
                    style: TextStyle(fontSize: 13, color: AppColors.grey)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}