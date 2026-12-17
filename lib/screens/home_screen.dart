import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../app_colors.dart';
import '../theme_controller.dart';
import '../models/campus_event.dart';
import '../models/room.dart';
import '../services/event_service.dart';
import 'bottom_navigation.dart';
import 'search_room_page.dart';
import 'my_account_page.dart';
import 'map_page.dart';
import 'room_details.dart';

const String _api = 'https://suroom.youcantdrop.com/api';

bool get _d => ThemeController.isDark.value;
Color get _appBarBg => _d ? const Color(0xFF2A2A2A) : Colors.white;
Color get _logoRM => _d ? const Color(0xFF40827B) : AppColors.teal;
Color get _logoOO => _d ? const Color(0xFF579D49) : AppColors.green;
Color get _bellBg => _d ? const Color(0xFFADC834) : AppColors.lime;
Color get _bellIcon => _d ? const Color(0xFF40827B) : AppColors.teal;
Color get _viewAll => _d ? Colors.white : AppColors.lime;
Color get _eventDate => _d ? Colors.white : AppColors.teal;
Color get _eventInfo => _d ? Colors.white70 : AppColors.grey;
Color get _tileIconBg => _d ? AppColors.green : AppColors.teal;
Color get _mapBg => _d ? const Color(0xFFADC834) : AppColors.lime;
Color get _claimBg => _d ? AppColors.darkYellow : const Color(0xFF8B7B4E);
Color get _claimText => _d ? AppColors.onCard : Colors.white;



String _claimTime(String? v) {
  if (v == null) return '';
  final ms = int.tryParse(v);
  final t = ms != null
      ? DateTime.fromMillisecondsSinceEpoch(ms)
      : DateTime.tryParse(v)?.toLocal();
  if (t == null) return v;
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}


Future<Room?> _fetchMyClaimedRoom() async {
  try {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return null;

    final me = await http.get(
      Uri.parse('$_api/me'),
      headers: {'Authorization': token},
    );
    print('ME: status=${me.statusCode}');
    print('ME: body=${me.body}');
    if (me.statusCode != 200) return null;

    final data = jsonDecode(me.body);
    final c = data is Map ? data['claim'] : null;
    if (c is! Map) return null;


    final building = c['building']?.toString();
    final code = c['room']?.toString();
    if (building == null || code == null) return null;

    final r = await http.get(
      Uri.parse(
          '$_api/room/${Uri.encodeComponent(building)}/${Uri.encodeComponent(code)}'),
      headers: {'Authorization': token},
    );
    print('ROOM-API: status=${r.statusCode}');
    if (r.statusCode != 200) return null;

    return Room.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  } catch (e) {
    print('ME: error=$e');
    return null;
  }
}

class HomeScreen extends StatefulWidget {
  final int initialTab;
  const HomeScreen({super.key, this.initialTab = 0});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isDark,
      builder: (context, _, __) => Scaffold(
        backgroundColor: AppColors.blue_background,
        appBar: _tab == 0
            ? _buildAppBar(context, (tab) {
          if (tab != null) setState(() => _tab = tab);
        })
            : null,
        body: switch (_tab) {
          0 => const _HomeBody(),
          1 => SearchPage(onBack: () => setState(() => _tab = 0)),
          2 => MapPage(onBack: () => setState(() => _tab = 0)),
          3 => Accountpage(onBack: () => setState(() => _tab = 0)),
          _ => const _HomeBody(),
        },
        bottomNavigationBar: BottomNav(
          current: _tab,
          onTap: (i) => setState(() => _tab = i),
        ),
      ),
    );
  }
}

class _HomeBody extends StatefulWidget {
  const _HomeBody();

  @override
  State<_HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends State<_HomeBody> {
  late Future<Room?> _claimed = _fetchMyClaimedRoom();

  void _reload() {
    if (!mounted) return;
    setState(() {
      _claimed = _fetchMyClaimedRoom();
    });
  }

  void _go(String route) {
    Navigator.pushNamed(context, route).then((_) => _reload());
  }

  void _openRoom(Room room) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RoomDetails(),
        settings: RouteSettings(arguments: {'room': room}),
      ),
    ).then((_) => _reload());
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        FutureBuilder<Room?>(
          future: _claimed,
          builder: (context, snap) {
            final room = snap.data;
            if (room != null) {
              return _ClaimedRoomCard(
                room: room,
                onOpen: () => _openRoom(room),
              );
            }
            return const _ActivitiesCard();
          },
        ),
        const SizedBox(height: 12),
        _ActionTile(
          icon: Icons.location_on_outlined,
          title: 'Nearest Empty Room',
          subtitle: 'Nearest rooms with no activity',
          onClick: () => _go('/nearest_room'),
        ),
        const SizedBox(height: 12),
        _ActionTile(
          icon: Icons.search,
          title: 'Search Room',
          subtitle: 'Search by room ID or filters',
          onClick: () => _go('/search_room_page'),
        ),
        const SizedBox(height: 16),
        _CampusMapButton(onTap: () => _go('/map_page')),
      ],
    );
  }
}


class _ClaimedRoomCard extends StatelessWidget {
  final Room room;
  final VoidCallback onOpen;
  const _ClaimedRoomCard({required this.room, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final icons = room.attributes
        .where(AttributeTags.attributeIcons.containsKey)
        .take(3)
        .map((f) => AttributeTags.attributeIcons[f]!)
        .toList();
    final until = room.claimUntil;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: _claimBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_outlined, color: _claimText, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Your Claimed Room',
                  style: TextStyle(
                    color: _claimText,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpen,
                child: Text(
                  'View details →',
                  style: TextStyle(
                    color: _d ? _claimText : _viewAll,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: onOpen,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(8),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 5, color: AppColors.green),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('${room.building} ${room.code}',
                                      style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.dark)),
                                ),
                                ...icons,
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              until != null
                                  ? 'Yours until ${_claimTime(until)}'
                                  : 'Yours for the rest of the day',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: _d ? AppColors.lime : AppColors.green),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Center(
                      child: Icon(Icons.chevron_right,
                          color: AppColors.dark, size: 32),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 40),
          Text(
            'Your location is tracked to ensure you are in this room',
            style: TextStyle(color: _claimText, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            'Please make sure to release the room once you are done with it',
            style: TextStyle(color: _claimText, fontSize: 14),
          ),
        ],
      ),
    );
  }
}



PreferredSizeWidget _buildAppBar(
    BuildContext context, void Function(int?) onReturn) {
  return AppBar(
    toolbarHeight: 80,
    backgroundColor: _appBarBg,
    surfaceTintColor: _appBarBg,
    systemOverlayStyle: SystemUiOverlayStyle(
      statusBarColor: _appBarBg,
      statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
      statusBarBrightness: _d ? Brightness.dark : Brightness.light,
    ),
    title: RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: 'SU',
            style: TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.w900,
              color: AppColors.blue,
              letterSpacing: -1,
            ),
          ),
          TextSpan(
            text: 'R',
            style: TextStyle(
                fontSize: 36, fontWeight: FontWeight.w800, color: _logoRM),
          ),
          TextSpan(
            text: 'OO',
            style: TextStyle(
                fontSize: 36, fontWeight: FontWeight.w800, color: _logoOO),
          ),
          TextSpan(
            text: 'M',
            style: TextStyle(
                fontSize: 36, fontWeight: FontWeight.w800, color: _logoRM),
          ),
        ],
      ),
    ),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: _bellBg,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: IconButton(
            icon: Icon(Icons.notifications_none, color: _bellIcon),
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
          ),
        ),
      ),
    ],
  );
}

class _ActivitiesCard extends StatelessWidget {
  const _ActivitiesCard();

  static const _months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
  ];

  static DateTime _date(CampusEvent e) =>
      EventService.nextDate(e) ?? DateTime.now();

  static String _hm(String t) => t.length >= 5 ? t.substring(0, 5) : t;

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text,
        style: const TextStyle(color: Colors.white70, fontSize: 14)),
  );

  void _open(BuildContext context) {
    Navigator.pushNamed(context, '/activities');
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _open(context),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome_outlined,
                    color: Colors.white, size: 28),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    'Campus Activities',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _open(context),
                  child: Text(
                    'View all →',
                    style: TextStyle(
                      color: _viewAll,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Upcoming events',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<CampusEvent>>(
              future: EventService.fetchUpcomingEvents(),
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return _note('Loading events…');
                }
                if (snap.hasError) return _note('Events could not be loaded.');
                final events = snap.data ?? [];
                if (events.isEmpty) return _note('No upcoming events.');

                return Column(
                  children: [
                    for (final e in events.take(2)) ...[
                      _EventItem(
                        day: _date(e).day.toString().padLeft(2, '0'),
                        month: _months[_date(e).month - 1],
                        title: e.eventName,
                        info:
                        '${_hm(e.startTime)} · ${e.building} ${e.roomcode}',
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EventItem extends StatelessWidget {
  final String day, month, title, info;
  const _EventItem({
    required this.day,
    required this.month,
    required this.title,
    required this.info,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 60,
            child: Column(
              children: [
                Text(day,
                    style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w600,
                        color: _eventDate)),
                Text(month,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _eventDate)),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark)),
                const SizedBox(height: 8),
                Text(info, style: TextStyle(fontSize: 14, color: _eventInfo)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onClick;
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onClick,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onClick,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(6),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 76,
                color: _tileIconBg,
                child: Icon(icon, color: Colors.white, size: 28),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 22, 10, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: AppColors.dark)),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          style:
                          TextStyle(fontSize: 15, color: AppColors.dark)),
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
}

class _CampusMapButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CampusMapButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _mapBg,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            color: _mapBg,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Icon(Icons.map_outlined, color: AppColors.dark),
              const SizedBox(width: 16),
              Expanded(
                child: Text('Campus map',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark)),
              ),
              Icon(Icons.arrow_forward, color: AppColors.teal),
            ],
          ),
        ),
      ),
    );
  }
}