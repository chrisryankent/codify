import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart' show TargetPlatform;

/// Firebase configuration options for different platforms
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
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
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

  /// Web Firebase configuration

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyC4CyYPUgCODLiERC0TVF7GrmKYMCZfb_8',
    appId: '1:720466093263:web:5d9d5597b06fc0dc6e43ba',
    messagingSenderId: '720466093263',
    projectId: 'codify-641cd',
    authDomain: 'codify-641cd.firebaseapp.com',
    storageBucket: 'codify-641cd.firebasestorage.app',
    measurementId: 'G-EZ0PR78VMZ',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA56Pvdt9AW5lkDLmFzpMZrmtcsT9O9Ebc',
    appId: '1:720466093263:android:607574fda90c39bc6e43ba',
    messagingSenderId: '720466093263',
    projectId: 'codify-641cd',
    storageBucket: 'codify-641cd.firebasestorage.app',
  );

  /// Android Firebase configuration

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyB3iP8U8WUe3v6BUifNzn2kdRV8lHOtgd0',
    appId: '1:720466093263:ios:48e151fa8117657f6e43ba',
    messagingSenderId: '720466093263',
    projectId: 'codify-641cd',
    storageBucket: 'codify-641cd.firebasestorage.app',
    iosBundleId: 'com.example.codify',
  );

  /// iOS Firebase configuration

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyB3iP8U8WUe3v6BUifNzn2kdRV8lHOtgd0',
    appId: '1:720466093263:ios:48e151fa8117657f6e43ba',
    messagingSenderId: '720466093263',
    projectId: 'codify-641cd',
    storageBucket: 'codify-641cd.firebasestorage.app',
    iosBundleId: 'com.example.codify',
  );

  /// macOS Firebase configuration

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyC4CyYPUgCODLiERC0TVF7GrmKYMCZfb_8',
    appId: '1:720466093263:web:f94f1fa433365ab36e43ba',
    messagingSenderId: '720466093263',
    projectId: 'codify-641cd',
    authDomain: 'codify-641cd.firebaseapp.com',
    storageBucket: 'codify-641cd.firebasestorage.app',
    measurementId: 'G-LBDGNDXVN4',
  );
}
