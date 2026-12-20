import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

const _demoProject = 'demo-campusmarket-step3';
const _cloudProject = String.fromEnvironment('FIREBASE_PROJECT_ID');
const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
const _cloudBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

// Mirror the shared project's text-only listing flow in a local demo.
const _textOnlyDemo = bool.fromEnvironment('TEXT_ONLY_DEMO');

FirebaseStorage? get campusStorage {
  if (_cloudProject.isEmpty) {
    return _textOnlyDemo ? null : FirebaseStorage.instance;
  }
  return _cloudBucket.isEmpty ? null : FirebaseStorage.instance;
}

Future<void> initializeCampusFirebase() async {
  if (_cloudProject.isNotEmpty) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
        appId: String.fromEnvironment('FIREBASE_APP_ID'),
        messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
        projectId: _cloudProject,
        storageBucket: _cloudBucket == '' ? null : _cloudBucket,
        authDomain: _authDomain == '' ? null : _authDomain,
      ),
    );
    return;
  }

  await Firebase.initializeApp(
    options: FirebaseOptions(
      apiKey: 'AIzaSyDemoCampusMarketStep3Only00000000',
      appId:
          '1:1234567890:${kIsWeb ? 'web' : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android')}:abcdef0123456789',
      messagingSenderId: '1234567890',
      projectId: _demoProject,
      storageBucket: '$_demoProject.appspot.com',
    ),
  );
  await FirebaseAuth.instance.useAuthEmulator(
    firebaseEmulatorHost,
    9099,
    automaticHostMapping: false,
  );
  FirebaseFirestore.instance.useFirestoreEmulator(
    firebaseEmulatorHost,
    8180,
    automaticHostMapping: false,
  );
  await FirebaseStorage.instance.useStorageEmulator(
    firebaseEmulatorHost,
    9199,
    automaticHostMapping: false,
  );
}

String get firebaseEmulatorHost {
  const host = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '',
  );
  return host.isNotEmpty
      ? host
      : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
      ? '10.0.2.2'
      : '127.0.0.1';
}

String resolveListingPhoto(String source) {
  if (source.startsWith('assets/images/')) return source;
  final uri = Uri.tryParse(source);
  if (uri == null || uri.userInfo.isNotEmpty) return '';

  // Only display downloads from the configured listing photo bucket.
  final local = _cloudProject.isEmpty;
  final bucket = local ? '$_demoProject.appspot.com' : _cloudBucket;
  if (bucket.isEmpty) return '';
  try {
    final path = uri.pathSegments.join('/');
    if (!path.startsWith('v0/b/$bucket/o/listing-photos/')) return '';
  } on FormatException {
    // A malformed filename in a record should not break the whole card.
    return '';
  }
  if (!local) {
    return uri.scheme == 'https' &&
            uri.host == 'firebasestorage.googleapis.com' &&
            uri.port == 443
        ? source
        : '';
  }
  if (uri.scheme != 'http' || uri.port != 9199) return '';
  return uri.replace(host: firebaseEmulatorHost).toString();
}
