import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Points Auth and Firestore at the local emulators when the app is built
/// with --dart-define=USE_FIREBASE_EMULATOR=true. Production builds never
/// set it, so this is a no-op there.
const bool useFirebaseEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');

const int _firestorePort = int.fromEnvironment(
  'FIRESTORE_EMULATOR_PORT',
  defaultValue: 8080,
);

Future<void> connectFirebaseEmulatorIfEnabled() async {
  if (!useFirebaseEmulator) return;
  await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
  FirebaseFirestore.instance.useFirestoreEmulator('localhost', _firestorePort);
}
