import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../models/room.dart';
import '../models/room_availability.dart';
import '../models/schedule.dart';
import '../services/room_service.dart';
import '../services/schedule_service.dart';
import 'package:flutter/services.dart';

class SearchPage extends StatelessWidget {
  final VoidCallback? onBack;

  const SearchPage({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return _SearchPageContent(onBack: onBack);
  }
}
class _SearchPageContent extends StatefulWidget {
  final VoidCallback? onBack;

  const _SearchPageContent({this.onBack});

  @override
  State<_SearchPageContent> createState() => _SearchPageContentState();
}

class _SearchPageContentState extends State<_SearchPageContent> {
  final TextEditingController searchController = TextEditingController();


  static const _excludedBuildings = {'KCC', 'OUT', 'SUNUM', 'ALT', 'COA', 'SC'};

  String building = 'Any building';
  String roomType = 'Any room type';
  String capacity = 'Any capacity';
  String facility = 'Any facilities';

  String searchQuery = '';
  bool ascending = true;


  List<Room> allRooms = [];
  bool loading = true;
  String? error;


  final Map<String, List<Schedule>?> schedules = {};
  final Set<String> loadingSchedules = {};

  @override
  void initState() {
    super.initState();
    loadRooms();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  String roomName(Room r) => '${r.building_code} ${r.room_code}';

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
            .where((r) => !_excludedBuildings.contains(r.building_code))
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


  Future<void> loadSchedules(List<Room> rooms) async {
    final todo = rooms
        .where((r) =>
    !schedules.containsKey(roomName(r)) &&
        !loadingSchedules.contains(roomName(r)))
        .toList();
    if (todo.isEmpty) return;
    setState(() => loadingSchedules.addAll(todo.map(roomName)));

    const batchSize = 4;
    for (var i = 0; i < todo.length; i += batchSize) {
      final batch = todo.skip(i).take(batchSize).toList();
      final results = await Future.wait(batch.map((r) async {
        try {
          return await ScheduleService.fetchSchedules(
            buildingCode: r.building_code,
            roomCode: r.room_code,
          );
        } catch (e) {
          return null;
        }
      }));
      if (!mounted) return;
      setState(() {
        for (var j = 0; j < batch.length; j++) {
          schedules[roomName(batch[j])] = results[j];
          loadingSchedules.remove(roomName(batch[j]));
        }
      });
    }
  }

  List<String> get buildingOptions {
    final list = allRooms.map((r) => r.building_code).toSet().toList()..sort();
    return ['Any building', ...list];
  }

  List<String> get roomTypeOptions {
    final list = allRooms
        .map((r) => r.category)
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['Any room type', ...list];
  }

  List<String> get facilityOptions {
    final set = <String>{};
    for (final r in allRooms) {
      set.addAll(r.attributes);
    }
    return ['Any facilities', ...(set.toList()..sort())];
  }

  List<Room> get filteredRooms {
    final result = allRooms.where((room) {
      String plain(String s) => s.toLowerCase().replaceAll(' ', '');
      final idMatch = plain(roomName(room)).contains(plain(searchQuery));

      final buildingMatch =
          building == 'Any building' || room.building_code == building;

      final typeMatch =
          roomType == 'Any room type' || room.category == roomType;

      final int roomCapacity = room.capacity;

      final capacityMatch = capacity == 'Any capacity' ||
          (capacity == '1-20' && roomCapacity <= 20) ||
          (capacity == '21-50' &&
              roomCapacity >= 21 &&
              roomCapacity <= 50) ||
          (capacity == '50+' && roomCapacity > 50);

      final facilityMatch = facility == 'Any facilities' ||
          room.attributes.contains(facility);

      return idMatch &&
          buildingMatch &&
          typeMatch &&
          capacityMatch &&
          facilityMatch;
    }).toList();

    result.sort((a, b) => ascending
        ? roomName(a).compareTo(roomName(b))
        : roomName(b).compareTo(roomName(a)));

    return result;
  }

  void search() {
    setState(() {
      searchQuery = searchController.text.trim();
    });
    loadSchedules(filteredRooms);
  }

  void resetFilters() {
    setState(() {
      building = 'Any building';
      roomType = 'Any room type';
      capacity = 'Any capacity';
      facility = 'Any facilities';
      searchQuery = '';
      searchController.clear();
      ascending = true;
    });
    loadSchedules(filteredRooms);
  }


  String availabilityText(Room room) {
    if (loadingSchedules.contains(roomName(room))) return 'Checking…';
    final list = schedules[roomName(room)];
    if (list == null) return 'Unknown';

    final now = DateTime.now();
    final nowMin = now.hour * 60 + now.minute;
    final av = RoomAvailability.compute(list, now, nowMin, nowMin + 1);

    if (av.isFree) {
      return av.until != null ? 'Free until ${av.until}' : 'Free';
    }
    final s = av.current;
    String kind = 'Event';
    if (s != null && s.type == 'course') {
      kind = 'Class';
    } else if (s != null) {
      final n = s.event_name.toLowerCase();
      if (n.contains('exam') ||
          n.contains('midterm') ||
          n.contains('final') ||
          n.contains('quiz')) {
        kind = 'Exam';
      }
    }
    return 'Ongoing $kind until ${av.until}';
  }

  Widget filterDropdown(
      String title,
      String value,
      List<String> options,
      ValueChanged<String?> onChanged,
      ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 10,
                color: AppColors.grey,
              ),
            ),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                isDense: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down,
                  size: 17,
                  color: AppColors.teal,
                ),
                style: const TextStyle(
                  color: AppColors.dark,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                dropdownColor: AppColors.cream,
                items: options.map((option) {
                  return DropdownMenuItem<String>(
                    value: option,
                    child: Text(
                      option,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget facilityIcon(IconData icon) {
    return Icon(
      icon,
      size: 19,
      color: AppColors.teal,
    );
  }

  Widget roomCard(Room room) {
    final facilities = room.attributes;
    final List<RoomAttributeIcon> facilityIcons = [];
    for (final facility in facilities) {
      if (AttributeTags.attributeIcons.containsKey(facility)) {
        facilityIcons.add(AttributeTags.attributeIcons[facility]!);
      }
    }

    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(
          context,
          '/room_details',
          arguments: {
            'room': room,
          },
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(8),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 4,
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 11,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              roomName(room),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppColors.dark,
                              ),
                            ),
                          ),
                          Row(
                            children: facilityIcons,
                          ),
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.chevron_right,
                            size: 25,
                            color: AppColors.dark,
                          ),
                        ],
                      ),
                      const SizedBox(height: 13),
                      Text(
                        availabilityText(room),
                        style: const TextStyle(
                          color: AppColors.teal,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = filteredRooms;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: AppColors.blue_background,
        surfaceTintColor: AppColors.blue_background,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColors.blue_background,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        title: Text('Search Rooms',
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
              onPressed: () {
                if (widget.onBack != null) {
                  widget.onBack!();
                } else {
                  Navigator.maybePop(context);
                }
              },
            ),
          ],
        ),
      ),
      backgroundColor: AppColors.blue_background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 22,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Search by ID or narrow down with filters.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.grey,
                ),
              ),

              const SizedBox(height: 12),


              const Text(
                'Room ID (optional)',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.dark,
                ),
              ),

              const SizedBox(height: 5),

              TextField(
                controller: searchController,
                onChanged: (text) => setState(() => searchQuery = text.trim()),
                onSubmitted: (_) => search(),
                decoration: InputDecoration(
                  hintText: 'e.g. FASS G015',
                  hintStyle: TextStyle(
                    color: AppColors.grey,
                    fontSize: 12,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: AppColors.teal,
                  ),
                  filled: true,
                  fillColor: AppColors.cream,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // FILTERS
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filters',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.dark,
                    ),
                  ),
                  TextButton(
                    onPressed: resetFilters,
                    child: const Text(
                      'Reset',
                      style: TextStyle(
                        color: AppColors.teal,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),

              Row(
                children: [
                  filterDropdown(
                    'Building',
                    building,
                    buildingOptions,
                        (value) => setState(() => building = value!),
                  ),
                  const SizedBox(width: 9),
                  filterDropdown(
                    'Room type',
                    roomType,
                    roomTypeOptions,
                        (value) => setState(() => roomType = value!),
                  ),
                ],
              ),

              const SizedBox(height: 9),

              Row(
                children: [
                  filterDropdown(
                    'Capacity',
                    capacity,
                    ['Any capacity', '1-20', '21-50', '50+'],
                        (value) => setState(() => capacity = value!),
                  ),
                  const SizedBox(width: 9),
                  filterDropdown(
                    'Facilities',
                    facility,
                    facilityOptions,
                        (value) => setState(() => facility = value!),
                  ),
                ],
              ),

              const SizedBox(height: 15),

              CustomButton(
                  width: double.infinity,
                  height: 43,
                  onPressed: search,
                  text: 'Search'),

              const SizedBox(height: 18),


              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    loading ? 'Loading rooms…' : '${results.length} rooms found',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.dark,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() => ascending = !ascending);
                    },
                    icon: Icon(
                      ascending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                      size: 14,
                      color: AppColors.teal,
                    ),
                    label: const Text(
                      'Room ID',
                      style: TextStyle(
                        color: AppColors.teal,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 6),


              if (loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(30),
                    child: CircularProgressIndicator(color: AppColors.teal),
                  ),
                )
              else if (error != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(
                      children: [
                        const Text(
                          'Rooms could not be loaded.',
                          style: TextStyle(color: AppColors.grey),
                        ),
                        TextButton(
                          onPressed: loadRooms,
                          child: const Text(
                            'Try again',
                            style: TextStyle(color: AppColors.teal),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (results.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Text(
                        'No rooms found.',
                        style: TextStyle(color: AppColors.grey),
                      ),
                    ),
                  )
                else
                  ...results.map(roomCard),
            ],
          ),
        ),
      ),
    );
  }
}