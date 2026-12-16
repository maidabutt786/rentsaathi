// DEV PLACEHOLDER. Do not put real keys in Git.
//
// Run `flutterfire configure` on your laptop and let it replace this file with the
// real options for the shared RentSaathi Firebase project. The placeholder below is
// enough for the Emulator Suite because emulators accept any project id.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('RentSaathi mobile supports Android and iOS.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:android:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'rentsaathi-e08ef',
    storageBucket: 'rentsaathi-e08ef.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:ios:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'rentsaathi-e08ef',
    storageBucket: 'rentsaathi-e08ef.firebasestorage.app',
    iosBundleId: 'pk.edu.uog.rentsaathi',
  );
}
