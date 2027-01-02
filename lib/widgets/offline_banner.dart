import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/event_provider.dart';
import '../providers/room_provider.dart';
import '../providers/user_provider.dart';

/// Shows a banner above every screen while the app uses saved data.
class OfflineBanner extends StatefulWidget {
  final Widget child;

  const OfflineBanner({super.key, required this.child});

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  late final RoomProvider _rooms;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _rooms = context.read<RoomProvider>();
    _offline = _rooms.offline;
    _rooms.addListener(_onRoomsChanged);
  }

  @override
  void dispose() {
    _rooms.removeListener(_onRoomsChanged);
    super.dispose();
  }

  void _onRoomsChanged() {
    if (!mounted || _rooms.offline == _offline) return;
    setState(() => _offline = _rooms.offline);

    // Connection is back: refresh the other data too
    if (!_offline) {
      context.read<UserProvider>().refresh();
      context.read<EventProvider>().load();
    }
  }

  String get _message {
    final t = _rooms.lastUpdated;
    if (t == null) return 'You are offline.';

    String two(int n) => n.toString().padLeft(2, '0');
    return 'Offline. Data may be out of date.\n'
        'Last updated ${two(t.day)}.${two(t.month)} '
        '${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_offline)
          Material(
            color: const Color(0xFFFFE08A),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.cloud_off,
                      size: 20,
                      color: Color(0xFF3A2E00),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _message,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF3A2E00),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: _offline,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}