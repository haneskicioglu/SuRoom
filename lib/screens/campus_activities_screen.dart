import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../theme_controller.dart';
import '../models/campus_event.dart';
import '../services/event_service.dart';

import 'package:provider/provider.dart';
import '../providers/event_provider.dart';

class CampusActivitiesScreen extends StatefulWidget {
  const CampusActivitiesScreen({super.key});

  @override
  State<CampusActivitiesScreen> createState() => _CampusActivitiesScreenState();
}

class _CampusActivitiesScreenState extends State<CampusActivitiesScreen> {
  static const _darkTeal = Color(0xFF2E6B5A);
  static const _filters = ['All activities', 'Today', 'This week'];
  static const _months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
  ];
  int _filter = 0;

  late final Future<List<CampusEvent>> _future =
  EventService.fetchUpcomingEvents();


  bool get _d => ThemeController.isDark.value;
  Color get _featuredBg => _d ? const Color(0xFF39564A) : _darkTeal;
  Color get _dateBoxBg => _d ? const Color(0xFF2A2A2A) : const Color(0xFF1E3A44);
  Color get _dateBoxMonth => _d ? const Color(0xFFE1F497) : Colors.white;
  Color get _rowDay => _d ? Colors.white : AppColors.teal;
  Color get _pillSelectedBg => _d ? AppColors.lime : _darkTeal;
  Color get _pillSelectedText => _d ? AppColors.onLime : Colors.white;
  Color get _pillText => _d ? Colors.white : _darkTeal;



  DateTime get _today {
    final t = DateTime.now().toUtc().add(const Duration(hours: 3));
    return DateTime(t.year, t.month, t.day);
  }

  DateTime _date(CampusEvent e) => EventService.nextDate(e) ?? _today;

  String _hm(String t) => t.length >= 5 ? t.substring(0, 5) : t;

  String _room(CampusEvent e) => '${e.building} ${e.roomcode}';

  List<CampusEvent> _shown(List<CampusEvent> all) {
    final t = _today;
    final weekEnd = t.add(const Duration(days: 7));
    return all.where((e) {
      final d = _date(e);
      if (_filter == 1) return d == t;
      if (_filter == 2) return d.isBefore(weekEnd);
      return true;
    }).toList();
  }

  String _badge(CampusEvent e) {
    final d = _date(e);
    if (d == _today) return 'TODAY';
    if (d.isBefore(_today.add(const Duration(days: 7)))) return 'THIS WEEK';
    return 'UPCOMING';
  }

  String _day(CampusEvent e) => _date(e).day.toString().padLeft(2, '0');
  String _month(CampusEvent e) => _months[_date(e).month - 1];

  Widget _message(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Text(text,
            style: TextStyle(fontSize: 15, color: AppColors.grey)),
      ),
    );
  }

  Widget _featured(CampusEvent e) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: _featuredBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(_badge(e),
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onLime)),
              ),
              const Spacer(),
              Container(
                width: 62,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _dateBoxBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  children: [
                    Text(_month(e),
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _dateBoxMonth)),
                    Text(_day(e),
                        style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
          Text(
            e.eventName,
            style: const TextStyle(
              fontSize: 30,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          if (e.occupier.isNotEmpty)
            Text(e.occupier,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          const SizedBox(height: 6),
          Text(
            e.club?['code']?.toString() ?? e.club?['name']?.toString() ?? '',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.teal),
          ),
          Row(
            children: [
              Expanded(
                child: Text('${_hm(e.startTime)} · ${_room(e)}',
                    style:
                    const TextStyle(fontSize: 12, color: Colors.white70)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _eventRow(CampusEvent e) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Text(_day(e),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: _rowDay)),
                Text(_month(e),
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.teal)),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.eventName,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark)),
                const SizedBox(height: 6),
                Text(
                    '${_hm(e.startTime)} – ${_hm(e.endTime)} · ${_room(e)}',
                    style: TextStyle(fontSize: 12, color: AppColors.grey)),
                if (e.occupier.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    e.club?['code']?.toString() ?? e.club?['name']?.toString() ?? '',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.teal),
                  ),

                  Text(e.occupier,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.teal)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Campus Activities',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
      ),
      body: FutureBuilder<List<CampusEvent>>(
        future: _future,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final shown = snap.hasData ? _shown(snap.data!) : <CampusEvent>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Text(
                "Today's events in the campus",
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.dark),
              ),
              const SizedBox(height: 18),
              Row(
                children: List.generate(_filters.length, (i) {
                  final selected = i == _filter;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i < 2 ? 12 : 0),
                      child: GestureDetector(
                        onTap: () => setState(() => _filter = i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected ? _pillSelectedBg : AppColors.cream,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _filters[i],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color:
                              selected ? _pillSelectedText : _pillText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),
              if (loading)
                _message('Loading events…')
              else if (snap.hasError)
                _message('Events could not be loaded.')
              else if (shown.isEmpty)
                  _message('No upcoming events.')
                else ...[
                    _featured(shown.first),
                    const SizedBox(height: 24),
                    if (shown.length > 1) ...[
                      Text(
                        'Coming up on campus',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.dark),
                      ),
                      const SizedBox(height: 12),
                      for (final e in shown.skip(1)) ...[
                        _eventRow(e),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ],
            ],
          );
        },
      ),
    );
  }
}