import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'models/room.dart';
import 'services/room_service.dart';

class DeepLinkHandler {
  DeepLinkHandler(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;
  final AppLinks _appLinks = AppLinks();

  StreamSubscription<Uri>? _subscription;
  Uri? _pendingUri;
  bool _authenticated = false;
  bool _dispatching = false;
  Uri? _firebaseActionUri(Uri incoming) {
    const allowedHosts = {
      'auth.suroom.youcantdrop.com',
      'suroom-cs310.firebaseapp.com',
    };

    final path =
        incoming.pathSegments.where((part) => part.isNotEmpty).join('/');

    final action = switch (path) {
      '__/auth/action' => incoming,
      '__/auth/links' =>
        Uri.tryParse(incoming.queryParameters['link'] ?? ''),
      _ => null,
    };

    if (action == null ||
        action.scheme != 'https' ||
        !allowedHosts.contains(action.host) ||
        action.pathSegments.where((part) => part.isNotEmpty).join('/') !=
            '__/auth/action') {
      return null;
    }

    return action;
  }
  bool _isEmailVerificationLink(Uri uri) => _firebaseActionUri(uri) != null;
  Future<void> _handleEmailVerification(Uri uri) async {
    final params = _firebaseActionUri(uri)!.queryParameters ?? {};
    if (params['mode'] != 'verifyEmail') {
      throw FormatException('Unsupported email action.');
    }

    final code = params['oobCode'];
    if (code == null || code.isEmpty) {
      throw FormatException('Verification code is missing.');
    }
    final currentUser = FirebaseAuth.instance.currentUser;
    await currentUser?.reload();

    if (FirebaseAuth.instance.currentUser?.emailVerified == true) return;
    debugPrint('Applying email action');
    await FirebaseAuth.instance.applyActionCode(code);
    debugPrint('Email action applied');
    await FirebaseAuth.instance.currentUser?.reload();
    debugPrint(
      'Reload complete; verified=${FirebaseAuth.instance.currentUser?.emailVerified}',
    );
  }
  Future<void> start() async {
    _subscription = _appLinks.uriLinkStream.listen(
      _receive,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Deep-link stream error: $error\n$stackTrace');
        _showError('Could not receive the link.');
      },
    );

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) _receive(initialUri);
    } catch (error, stackTrace) {
      debugPrint('Could not read initial deep link: $error\n$stackTrace');
      _showError('Could not open the link.');
    }
  }

  void setAuthenticated(bool value) {
    _authenticated = value;
    if (value) unawaited(_drain());
  }

  void _receive(Uri uri) {
    debugPrint('Link received: ${uri.host}${uri.path}');
    _pendingUri = uri;
    unawaited(_drain());
  }

  Future<void> _drain() async {
    final pending = _pendingUri;
    if (_dispatching || pending == null) return;
    final canOpen =
      _authenticated || _isEmailVerificationLink(pending);
    if (!canOpen) return;
    _dispatching = true;

    try {
      while (canOpen && _pendingUri != null) {
        final uri = _pendingUri!;
        _pendingUri = null;

        await WidgetsBinding.instance.endOfFrame;
        if (!canOpen) {
          _pendingUri = uri;
          break;
        }

        try {
          if (navigatorKey.currentState == null) {
            throw StateError('App navigator is not ready.');
          }
          await _open(uri);
        } catch (error, stackTrace) {
          debugPrint('Could not open deep link: $error\n$stackTrace');
          _showError('Could not open this link: $error');
        }
      }
    } finally {
      _dispatching = false;
      if (canOpen && _pendingUri != null) {
        unawaited(_drain());
      }
    }
  }

  Future<void> _open(Uri uri) async {
    if (uri.scheme != 'https' || (uri.host != 'suroom.youcantdrop.com' && uri.host != 'suroom-cs310.firebaseapp.com' && uri.host != 'auth.suroom.youcantdrop.com')) {
      throw FormatException('Unsupported link host.');
    }

    final path = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (_isEmailVerificationLink(uri)) {
      await _handleEmailVerification(uri);
      return;
    }
    if (path.length == 3 && path[0] == 'room') {
      final room = await _fetchRoom(path[1], path[2]);
      _push('/room_details', {'room': room});
      return;
    }

    if (path.length == 3 && path[0] == 'schedule') {
      final room = await _fetchRoom(path[1], path[2]);
      _push('/room_schedule', {
        'id': '${room.building} ${room.code}',
        'room': room,
      });
      return;
    }

    if (path.length == 2 && path[0] == 'building') {
      _push('/building_map', {'building': path[1]});
      return;
    }

    if (path.length == 1) {
      final route = switch (path[0]) {
        'map' => '/map_page',
        'activities' => '/activities',
        'notifications' => '/notifications',
        'search' => '/search_room_page',
        'nearest' => '/nearest_room',
        'account' => '/my_account_page',
        _ => null,
      };

      if (route != null) {
        _push(route);
        return;
      }
    }

    throw FormatException('Unsupported link path.');
  }

  Future<Room> _fetchRoom(String building, String code) async {
    final room = await RoomService.fetchRoomDetail(building, code);
    if (!_authenticated) {
      throw StateError('Sign-in is required to open this link.');
    }
    return room;
  }

  void _push(String route, [Object? arguments]) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) throw StateError('App navigator is not ready.');

    navigator.pushNamed(route, arguments: arguments);
  }

  void _showError(String message) {
    final context = navigatorKey.currentContext;
    if (context == null) {
      debugPrint(message);
      return;
    }

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
  }
}