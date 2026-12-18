import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

import '../app_colors.dart';
import '../theme_controller.dart';
import '../models/room.dart';

import 'package:provider/provider.dart';
import '../providers/claim_provider.dart';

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
  bool _sending = false;

  bool get _d => ThemeController.isDark.value;
  Color get _accent => _d ? AppColors.teal : AppColors.green;
  Color get _labelColor => _d ? Colors.white : AppColors.grey;
  Color get _hintColor => _d ? Colors.white70 : AppColors.grey;
  Color get _arrowColor => _d ? AppColors.teal : AppColors.dark;
  Color get _gpsBg => _d ? const Color(0xFF2A453A) : AppColors.cream;
  Color get _confirmText => _d ? AppColors.onLime : AppColors.dark;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('You are not signed in')),
          );
        }
        return;
      }
      debugPrint('Token: $token');
      final res = await http.post(
        Uri.parse('https://suroom.youcantdrop.com/api/claimroom'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': token,
        },
        body: jsonEncode({
          'building': widget.room.building,
          'room': widget.room.code,
          'reason': _purpose,
          if (_desc.text.trim().isNotEmpty) 'description': _desc.text.trim(),
          'until': _dontKnow ? null : _fmt(_until),
          'size': _group,
        }),
      );
      print('CLAIM: status=${res.statusCode}');
      print('CLAIM: body=${res.body}');
      if (!mounted) return;

      String msg = '';
      try {
        msg = (jsonDecode(res.body)['e'] ?? '').toString();
      } catch (_) {}

      if (res.statusCode == 200) {
        context.read<ClaimProvider>().refresh();
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.isNotEmpty ? msg : 'Error: ${res.statusCode}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connection error: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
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
    child: Text(t, style: TextStyle(fontSize: 15, color: _labelColor)),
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
            Container(width: 5, color: _accent),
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
                        free != null
                            ? 'Free until ${_fmt(free)}'
                            : 'Free for the rest of the day',
                        style: TextStyle(fontSize: 15, color: _accent)),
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
          statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
          statusBarBrightness: _d ? Brightness.dark : Brightness.light,
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Claim A Room',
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
                        style: TextStyle(fontSize: 17, color: AppColors.dark)),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              GestureDetector(
                onTap: () => setState(() => _dontKnow = !_dontKnow),
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(8),
                    border: _d
                        ? Border.all(color: AppColors.teal.withValues(alpha: 0.6))
                        : null,
                  ),
                  child: _dontKnow
                      ? Icon(Icons.check, color: AppColors.teal)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text("I don't know",
                    style: TextStyle(fontSize: 15, color: _labelColor)),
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
                      icon: Icon(Icons.keyboard_arrow_down, color: _arrowColor),
                      style: TextStyle(fontSize: 17, color: AppColors.dark),
                      items: _purposes
                          .map((p) => DropdownMenuItem(value: p, child: Text(p)))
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
                            style: TextStyle(fontSize: 17, color: AppColors.dark)),
                      ),
                      IconButton(
                        icon: Icon(Icons.remove, color: AppColors.teal),
                        onPressed:
                        _group > 1 ? () => setState(() => _group--) : null,
                      ),
                      IconButton(
                        icon: Icon(Icons.add, color: AppColors.teal),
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
              maxLength: 280,
              style: TextStyle(fontSize: 16, color: AppColors.dark),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Describe the event, agenda and who can attend…',
                hintStyle: TextStyle(color: _hintColor),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text('For club meetings and events. Details are visible to students.',
              style: TextStyle(fontSize: 13, color: _labelColor)),
          const SizedBox(height: 40),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _gpsBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined, color: AppColors.teal),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Occasional GPS check-in required',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.dark)),
                      const SizedBox(height: 4),
                      Text(
                          'Confirm you\'re at the room until you leave. Not being in the room for 10 minutes will automatically release the claim',
                          style: TextStyle(fontSize: 13, color: _labelColor)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.people_outline, size: 20, color: AppColors.teal),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Room, time and purpose will be visible to students.',
                    style: TextStyle(fontSize: 13, color: _labelColor)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 60,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: _confirmText,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: _confirmText),
                ),
              ),
              onPressed: _sending ? null : _submit,
              child: const Text('Confirm claim',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}