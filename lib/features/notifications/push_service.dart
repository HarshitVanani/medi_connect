import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Push notifications (Firebase Cloud Messaging).
///
/// The server (functions/index.js) sends: appointment confirmed, your turn is
/// coming, you are next, the doctor is calling you, request declined, report
/// reviewed, prescription ready; and to doctors: new OPD request, red-flag
/// symptoms. This class registers this phone for the signed-in user and shows
/// a banner when a message arrives while the app is open.
class PushService {
  PushService._();

  /// Lets a push that arrives while the app is open show as a banner.
  static final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

  static String? _uid;
  static final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  /// Call once the user is signed in (MainShell does this).
  static Future<void> start() async {
    if (kIsWeb) return; // web push needs a separate service worker (not set up)
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null || _uid == user.uid) return;
    _uid = user.uid;
    try {
      final FirebaseMessaging m = FirebaseMessaging.instance;
      final NotificationSettings s = await m.requestPermission();
      if (s.authorizationStatus == AuthorizationStatus.denied) return;
      final String? token = await m.getToken();
      if (token != null) await _save(user.uid, token);
      _subs.add(m.onTokenRefresh.listen((String t) => _save(user.uid, t)));
      _subs.add(FirebaseMessaging.onMessage.listen(_showBanner));
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (push): $e');
    }
  }

  /// Call before signing out, so this phone stops getting that user's alerts.
  static Future<void> forgetDevice() async {
    final String? uid = _uid;
    _uid = null;
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    if (kIsWeb || uid == null) return;
    try {
      final String? token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await FirebaseFirestore.instance.collection('users').doc(uid).update(<String, dynamic>{
          'fcmTokens': FieldValue.arrayRemove(<String>[token]),
        });
      }
    } catch (_) {}
  }

  static Future<void> _save(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set(<String, dynamic>{
        'fcmTokens': FieldValue.arrayUnion(<String>[token]),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (push token): $e');
    }
  }

  static void _showBanner(RemoteMessage msg) {
    final RemoteNotification? n = msg.notification;
    if (n == null) return;
    messengerKey.currentState?.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 6),
      content: Text([n.title, n.body].whereType<String>().join('\n')),
    ));
  }
}
