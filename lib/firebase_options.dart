import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for ios - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBPZMRAnKpXHW-R9WzmtfK_h5rWeSgFvmI',
    appId: '1:1018855313114:android:adb5041269f1094ea9dfe3',
    messagingSenderId: '1018855313114',
    projectId: 'mediconnect-4d773',
    storageBucket: 'mediconnect-4d773.firebasestorage.app',
  );
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBgZAULFHwWH43BR3szzh2IZTgeZvctwB8',
    appId: '1:1018855313114:web:f9cbf0b0d96776d5a9dfe3',
    messagingSenderId: '1018855313114',
    projectId: 'mediconnect-4d773',
    authDomain: 'mediconnect-4d773.firebaseapp.com',
    storageBucket: 'mediconnect-4d773.firebasestorage.app',
    measurementId: 'G-D5HP22DGH3',
  );
}
