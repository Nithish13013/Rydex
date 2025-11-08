import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for iOS.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCQ3Wx_bXMlGUTRVTLbS0DUgYDFasf9_ZU',
    appId: '1:285997620009:android:cf1bd34491f264ea93b538',
    messagingSenderId: '285997620009',
    projectId: 'rydexapp-6c46d',
    storageBucket: 'rydexapp-6c46d.firebasestorage.app',
  );
}
