import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../models/campus_event.dart';
import '../services/event_service.dart';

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

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  List<CampusEvent> _shown(List<CampusEvent> all) {
    final t = _today;
    final weekEnd = t.add(const Duration(days: 7));
    bool sameDay(DateTime d) =>
        d.year == t.year && d.month == t.month && d.day == t.day;
    final dayOnly = (DateTime d) => DateTime(d.year, d.month, d.day);

    return all.where((e) {
      if (_filter == 1) return sameDay(e.date);
      if (_filter == 2) return dayOnly(e.date).isBefore(weekEnd);
      return true;
    }).toList();
  }
  String _badge(CampusEvent e) {
    if (e.date == _today) return 'TODAY';
    if (e.date.isBefore(_today.add(const Duration(days: 7)))) return 'THIS WEEK';
    return 'UPCOMING';
  }

  String _day(CampusEvent e) => e.date.day.toString().padLeft(2, '0');
  String _month(CampusEvent e) => _months[e.date.month - 1];

  Widget _message(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Text(text,
            style: const TextStyle(fontSize: 15, color: AppColors.grey)),
      ),
    );
  }

  Widget _featured(CampusEvent e) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: _darkTeal,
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
                        color: AppColors.dark)),
              ),
              const Spacer(),
              Container(
                width: 62,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E3A44),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  children: [
                    Text(_month(e),
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white)),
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
            e.name,
            style: const TextStyle(
              fontSize: 30,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          if (e.contactName.isNotEmpty)
            Text(e.contactName,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text('${e.beginTime} · ${e.roomName}',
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
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: AppColors.teal)),
                Text(_month(e),
                    style: const TextStyle(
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
                Text(e.name,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark)),
                const SizedBox(height: 6),
                Text('${e.beginTime} – ${e.endTime} · ${e.roomName}',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.grey)),
                if (e.contactName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(e.contactName,
                      style: const TextStyle(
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
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: AppColors.dark, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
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
          print('FILTER $_filter: ${shown.length} / ${snap.data?.length} | dates: ${snap.data?.map((e) => e.date.toString().substring(0, 10)).toSet().toList()}');
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              const Text(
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
                        onTap: () {
                          print('TIK $i');
                          setState(() => _filter = i);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected ? _darkTeal : AppColors.cream,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _filters[i],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: selected ? Colors.white : _darkTeal,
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
                      const Text(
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