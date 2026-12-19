import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Points Auth, Firestore and Cloud Functions at the local emulators when the
/// app is built with --dart-define=USE_FIREBASE_EMULATOR=true. Production
/// builds never set it, so this is a no-op there.
const bool useFirebaseEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');

const int _authPort = int.fromEnvironment(
  'AUTH_EMULATOR_PORT',
  defaultValue: 9099,
);

const int _firestorePort = int.fromEnvironment(
  'FIRESTORE_EMULATOR_PORT',
  defaultValue: 8080,
);

/// 0 leaves Cloud Functions on production (older local test setups).
const int _functionsPort = int.fromEnvironment('FUNCTIONS_EMULATOR_PORT');

Future<void> connectFirebaseEmulatorIfEnabled() async {
  if (!useFirebaseEmulator) return;
  await FirebaseAuth.instance.useAuthEmulator('localhost', _authPort);
  FirebaseFirestore.instance.useFirestoreEmulator('localhost', _firestorePort);
  if (_functionsPort > 0) {
    FirebaseFunctions.instance.useFunctionsEmulator('localhost', _functionsPort);
    FirebaseFunctions.instanceFor(
      region: 'europe-west1',
    ).useFunctionsEmulator('localhost', _functionsPort);
  }
}
