import 'package:cloud_functions/cloud_functions.dart';

class PublicShareProfileService {
  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(
    region: 'europe-west1',
  );

  Future<void> refreshMyProfile() async {
    await _functions.httpsCallable('refreshMyPublicShareProfiles').call();
  }
}
