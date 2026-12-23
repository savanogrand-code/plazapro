import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

import 'core/config/env.dart';

/// Default [FirebaseOptions] for Plaza across Android, iOS, and Web.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDPROGtFYES5Vhv_3oADB2ciB2_HCDWcBI',
    appId: '1:1071611715615:web:a433aeac8493a580b1f52a',
    messagingSenderId: '1071611715615',
    projectId: 'plazapro-5d0fc',
    authDomain: 'plazapro-5d0fc.firebaseapp.com',
    storageBucket: 'plazapro-5d0fc.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDPROGtFYES5Vhv_3oADB2ciB2_HCDWcBI',
    appId: Env.fcmAndroidAppId,
    messagingSenderId: '1071611715615',
    projectId: 'plazapro-5d0fc',
    storageBucket: 'plazapro-5d0fc.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDPROGtFYES5Vhv_3oADB2ciB2_HCDWcBI',
    appId: '1:1071611715615:ios:a433aeac8493a580b1f52a',
    messagingSenderId: '1071611715615',
    projectId: 'plazapro-5d0fc',
    storageBucket: 'plazapro-5d0fc.firebasestorage.app',
    iosBundleId: 'com.plaza.plaza',
  );
}
