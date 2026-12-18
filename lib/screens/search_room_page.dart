import 'package:provider/provider.dart';
import '../providers/claim_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_colors.dart';
import '../theme_controller.dart';
import '../models/room.dart';
import '../services/room_service.dart';
import '../models/schedule.dart';

class SearchPage extends StatelessWidget {
  final VoidCallback? onBack;

  const SearchPage({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    final revision = context.select<ClaimProvider, int>((p) => p.revision);
    return _SearchPageContent(onBack: onBack, revision: revision);
  }
}

class _SearchPageContent extends StatefulWidget {
  final VoidCallback? onBack;

  final int revision;
  const _SearchPageContent({this.onBack, required this.revision});

  @override
  State<_SearchPageContent> createState() => _SearchPageContentState();
}

class _SearchPageContentState extends State<_SearchPageContent> {
  final TextEditingController searchController = TextEditingController();

  static const _excludedBuildings = {'KCC', 'OUT', 'SUNUM', 'ALT', 'COA', 'SC'};


  bool get _d => ThemeController.isDark.value;


  String building = 'Any building';
  String roomType = 'Any room type';
  String capacity = 'Any capacity';
  String facility = 'Any facilities';

  String searchQuery = '';
  bool ascending = true;

  List<Room> allRooms = [];
  bool loading = true;
  String? error;

  @override
  void didUpdateWidget(covariant _SearchPageContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) loadRooms();
  }

  int _request = 0;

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

  String roomName(Room r) => '${r.building} ${r.code}';

  Future<void> loadRooms() async {
    final request = ++_request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rooms = await RoomService.fetchRooms();
      if (!mounted || request != _request) return;
      setState(() {
        allRooms = rooms
            .where((r) => !_excludedBuildings.contains(r.building))
            .toList();
        loading = false;
      });
    } catch (e, s) {
      if (!mounted || request != _request) return;
      setState(() {
        error = '$e\n$s';
        loading = false;
      });
    }
  }

  List<String> get buildingOptions {
    final list = allRooms.map((r) => r.building).toSet().toList()..sort();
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
          building == 'Any building' || room.building == building;

      final typeMatch =
          roomType == 'Any room type' || room.category == roomType;

      final int roomCapacity = room.capacity;

      final capacityMatch = capacity == 'Any capacity' ||
          (capacity == '1-20' && roomCapacity <= 20) ||
          (capacity == '21-50' && roomCapacity >= 21 && roomCapacity <= 50) ||
          (capacity == '50+' && roomCapacity > 50);

      final facilityMatch =
          facility == 'Any facilities' || room.attributes.contains(facility);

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
  }

  String _hm(String t) =>
      RegExp(r'^\d{2}:\d{2}:\d{2}$').hasMatch(t) ? t.substring(0, 5) : t;

  bool _isExam(Schedule s) {
    final n = s.event_name.toLowerCase();
    return n.contains('exam') ||
        n.contains('midterm') ||
        n.contains('final') ||
        n.contains('quiz');
  }

  String availabilityText(Room room) {
    if (room.isMyClaim) return 'Claimed by you';
    String response = 'Unknown availability';
    if (room.availability == 'AVAILABLE') {
      response = 'Available';
    } else if (room.availability == 'RESERVED') {
      final event = room.currentEvent;
      if (event is Map && (event['eventName'] ?? '').toString().isNotEmpty) {
        response = '${event['eventName']} is ongoing';
      } else {
        response = 'Reserved';
      }
    } else if (room.availability == 'CLAIMED') {
      return 'Claimed';
    }
    final until = room.until;
    if (until != null && until.isNotEmpty) {
      response += ' until ${_hm(until)}';
    }
    return response;
  }
  Color availabilityColor(Room room) {
    if (room.availability == 'AVAILABLE') {
      return AppColors.teal;
    }
    else if (room.availability == 'RESERVED') {
      final event = room.currentEvent;
      if ( event?['isCourse'] == 1){
        if(_d){
          return const Color(0xFFFFAAD3);
        }
        return const Color(0xFFB63482);
      }
      if(_isExam(Schedule.fromJson(event))) {
        if(_d){
          return const Color(0xFFD0A2FF);
        }
        return const Color(0xFF532A7C);
      }
      if(_d){
        return const Color(0xFFFC8D83);
      }
      return const Color(0xFFFE6F6F);
    }
    else if (room.availability == 'CLAIMED') {
      return const Color(0xFF8D7B47);
    }
    return Colors.teal;
  }   


  Widget filterDropdown(
      String title,
      String value,
      List<String> options,
      ValueChanged<String?> onChanged,
      ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(fontSize: 10, color: AppColors.grey),
            ),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                isDense: true,
                icon: Icon(
                  Icons.keyboard_arrow_down,
                  size: 17,
                  color: AppColors.teal,
                ),
                style: TextStyle(
                  color: AppColors.dark,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                dropdownColor: AppColors.cream,
                items: options.map((option) {
                  return DropdownMenuItem<String>(
                    value: option,
                    child: Text(option, overflow: TextOverflow.ellipsis),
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

  Widget roomCard(Room room) {
    final List<RoomAttributeIcon> facilityIcons = [];
    for (final f in room.attributes) {
      if (AttributeTags.attributeIcons.containsKey(f)) {
        facilityIcons.add(AttributeTags.attributeIcons[f]!);
      }
    }

    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(
          context,
          '/room_details',
          arguments: {'room': room},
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
                  color: availabilityColor(room),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Expanded(
                child: Padding(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            roomName(room),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppColors.dark,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Wrap(
                                spacing: 4,
                                runSpacing: 6,
                                children: facilityIcons,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 25,
                            color: AppColors.dark,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        availabilityText(room),
                        style: TextStyle(
                          color: availabilityColor(room),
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
          statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
          statusBarBrightness: _d ? Brightness.dark : Brightness.light,
        ),
        title: Text(
          'Search Rooms',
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
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Search by ID or narrow down with filters.',
                style: TextStyle(fontSize: 12, color: AppColors.grey),
              ),
              const SizedBox(height: 12),
              Text(
                'Room ID (optional)',
                style: TextStyle(fontSize: 12, color: AppColors.dark),
              ),
              const SizedBox(height: 5),
              TextField(
                controller: searchController,
                style: TextStyle(color: AppColors.dark),
                onChanged: (text) => setState(() => searchQuery = text.trim()),
                onSubmitted: (_) => search(),
                decoration: InputDecoration(
                  hintText: 'e.g. FASS G015',
                  hintStyle: TextStyle(color: AppColors.grey, fontSize: 12),
                  prefixIcon: Icon(Icons.search, color: AppColors.teal),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Filters',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.dark,
                    ),
                  ),
                  TextButton(
                    onPressed: resetFilters,
                    child: Text(
                      'Reset',
                      style: TextStyle(color: AppColors.teal, fontSize: 11),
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
                    loading ? 'Loading rooms…' : '${results.length} room(s) found',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.dark,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => ascending = !ascending),
                    icon: Icon(
                      ascending ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 14,
                      color: AppColors.teal,
                    ),
                    label: Text(
                      'Room ID',
                      style: TextStyle(color: AppColors.teal, fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (loading)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: CircularProgressIndicator(color: AppColors.teal),
                  ),
                )
              else if (error != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(
                      children: [
                        Text(
                          'Rooms could not be loaded. Error: $error',
                          style: TextStyle(color: AppColors.grey),
                        ),
                        TextButton(
                          onPressed: loadRooms,
                          child: Text(
                            'Try again',
                            style: TextStyle(color: AppColors.teal),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (results.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(30),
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
