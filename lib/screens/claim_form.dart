import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../models/room.dart';

class ClaimRoomPage extends StatefulWidget {
  final Room room;
  final String? freeUntil;

  const ClaimRoomPage({super.key, required this.room, this.freeUntil});

  @override
  State<ClaimRoomPage> createState() => _ClaimRoomPageState();
}

class _ClaimRoomPageState extends State<ClaimRoomPage> {
  static const _purposes = ['Generic', 'Study', 'Club meeting', 'Event'];

  late TimeOfDay _until = _parse(widget.freeUntil) ??
      TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1)));
  bool _dontKnow = false;
  String _purpose = 'Generic';
  int _group = 1;
  final _desc = TextEditingController();

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  static TimeOfDay? _parse(String? t) {
    if (t == null) return null;
    final p = t.split(':');
    if (p.length < 2) return null;
    final h = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickUntil() async {
    final t = await showTimePicker(context: context, initialTime: _until);
    if (t != null) setState(() => _until = t);
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(t,
        style: const TextStyle(fontSize: 15, color: AppColors.grey)),
  );

  BoxDecoration get _box => BoxDecoration(
    color: AppColors.cream,
    borderRadius: BorderRadius.circular(8),
  );

  Widget _roomCard() {
    final r = widget.room;
    final icons = r.attributes
        .where(AttributeTags.attributeIcons.containsKey)
        .take(3)
        .map((f) => AttributeTags.attributeIcons[f]!)
        .toList();
    final free = _parse(widget.freeUntil);
    return Container(
      decoration: _box,
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: AppColors.green),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${r.building} ${r.code}',
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.dark)),
                        ),
                        ...icons,

                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                        free != null
                            ? 'Free until ${_fmt(free)}'
                            : 'Free for the rest of the day',
                        style: const TextStyle(
                            fontSize: 15, color: AppColors.green)),
                  ],
                ),
              ),
            ),
          ],
        ),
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
        title: const Text('Claim A Room',
            style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: AppColors.dark)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          _roomCard(),
          const SizedBox(height: 18),


          _label('Claiming Until'),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _dontKnow ? null : _pickUntil,
                  child: Container(
                    height: 58,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: _box,
                    child: Text(_dontKnow ? '—' : _fmt(_until),
                        style: const TextStyle(
                            fontSize: 17, color: AppColors.dark)),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              GestureDetector(
                onTap: () => setState(() => _dontKnow = !_dontKnow),
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: _box,
                  child: _dontKnow
                      ? const Icon(Icons.check, color: AppColors.teal)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text("I don't know",
                    style: TextStyle(fontSize: 15, color: AppColors.grey)),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(child: _label('Purpose')),
              const SizedBox(width: 16),
              Expanded(child: _label('Group size')),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: _box,
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _purpose,
                      isExpanded: true,
                      dropdownColor: AppColors.cream,
                      icon: const Icon(Icons.keyboard_arrow_down,
                          color: AppColors.dark),
                      style: const TextStyle(
                          fontSize: 17, color: AppColors.dark),
                      items: _purposes
                          .map((p) =>
                          DropdownMenuItem(value: p, child: Text(p)))
                          .toList(),
                      onChanged: (v) => setState(() => _purpose = v!),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  height: 58,
                  padding: const EdgeInsets.only(left: 18),
                  decoration: _box,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                            _group == 1 ? '1 person' : '$_group people',
                            style: const TextStyle(
                                fontSize: 17, color: AppColors.dark)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove, color: AppColors.teal),
                        onPressed: _group > 1
                            ? () => setState(() => _group--)
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.add, color: AppColors.teal),
                        onPressed: () => setState(() => _group++),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),


          _label('Event description (optional)'),
          Container(
            decoration: _box,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: TextField(
              controller: _desc,
              maxLines: 3,
              style: const TextStyle(fontSize: 16, color: AppColors.dark),
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'Describe the event, agenda and who can attend…',
                hintStyle: TextStyle(color: AppColors.grey),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
              'For club meetings and events. Details are visible to students.',
              style: TextStyle(fontSize: 13, color: AppColors.grey)),
          const SizedBox(height: 40),


          Container(
            padding: const EdgeInsets.all(16),
            decoration: _box,
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined, color: AppColors.teal),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Occasional GPS check-in required',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.dark)),
                      SizedBox(height: 4),
                      Text(
                          'Confirm you\'re at the room until you leave. Not being in the room for 10 minutes will automatically release the claim',
                          style:
                          TextStyle(fontSize: 13, color: AppColors.grey)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Icon(Icons.people_outline, size: 20, color: AppColors.teal),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                    'Room, time and purpose will be visible to students.',
                    style: TextStyle(fontSize: 13, color: AppColors.grey)),
              ),
            ],
          ),
          const SizedBox(height: 16),


          SizedBox(
            height: 60,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.dark,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: const BorderSide(color: AppColors.dark),
                ),
              ),
              onPressed: () {},
              child: const Text('Confirm claim',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}