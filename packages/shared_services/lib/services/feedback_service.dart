import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

/// Sends a bug report or feedback to the Snako team (admin panel → Reports).
/// Works with or without an account.
class FeedbackService {
  FeedbackService._();

  /// [type] is bug, feedback, complaint or idea; [app] is customer, driver
  /// or partner.
  static Future<void> submit({
    required String type,
    required String app,
    required String message,
    String? contact,
    String? appVersion,
  }) async {
    try {
      await FirebaseFunctions.instanceFor(
        region: 'europe-west1',
      ).httpsCallable('submitFeedback').call({
        'type': type,
        'app': app,
        'message': message,
        if (contact != null && contact.trim().isNotEmpty) 'contact': contact.trim(),
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
        if (appVersion != null) 'appVersion': appVersion,
      });
    } on FirebaseFunctionsException catch (error) {
      throw Exception(error.message ?? 'Could not send your report.');
    }
  }
}
