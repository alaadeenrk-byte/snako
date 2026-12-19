import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

enum HandoverStage { pickup, delivery }

/// A secret handover code and the QR link that carries it.
class HandoverCode {
  final String code;
  final Uri qrUrl;

  const HandoverCode(this.code, this.qrUrl);
}

/// A delivery a driver records for a store or customer outside Snako.
class DriverJob {
  final String id;
  final String storeName;
  final String customerName;
  final String note;
  final String status;
  final Uri pickupUrl;
  final Uri deliveryUrl;
  final DateTime? createdAt;
  final bool pickupConfirmed;
  final bool deliveryConfirmed;

  const DriverJob({
    required this.id,
    required this.storeName,
    required this.customerName,
    required this.note,
    required this.status,
    required this.pickupUrl,
    required this.deliveryUrl,
    required this.createdAt,
    required this.pickupConfirmed,
    required this.deliveryConfirmed,
  });

  factory DriverJob.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    bool confirmed(String stage) =>
        (data[stage] as Map?)?['confirmedAt'] != null;
    return DriverJob(
      id: doc.id,
      storeName: data['storeName'] as String? ?? '',
      customerName: data['customerName'] as String? ?? '',
      note: data['note'] as String? ?? '',
      status: data['status'] as String? ?? 'created',
      pickupUrl: Uri.parse(data['pickupUrl'] as String? ?? ''),
      deliveryUrl: Uri.parse(data['deliveryUrl'] as String? ?? ''),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      pickupConfirmed: confirmed('pickup'),
      deliveryConfirmed: confirmed('delivery'),
    );
  }
}

/// Pickup and delivery proof. The store holds the pickup code, the customer
/// holds the delivery code, and the driver scans them to move the order on.
class HandoverService {
  HandoverService({FirebaseFunctions? functions, FirebaseFirestore? firestore})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1'),
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _firestore;

  /// The store's pickup code or the customer's delivery code for an order.
  Future<HandoverCode> getCode(String orderId, HandoverStage stage) async {
    final result = await _functions.httpsCallable('getHandoverCode').call({
      'orderId': orderId,
      'stage': stage.name,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    return HandoverCode(
      data['code'] as String,
      Uri.parse(data['qrUrl'] as String),
    );
  }

  /// Store: sends an order to every available driver near the store; the
  /// first to accept takes it. Returns how many drivers were told.
  Future<int> sendToNearbyDrivers(String orderId) async {
    final result = await _functions
        .httpsCallable('broadcastOrderToDrivers')
        .call({'orderId': orderId});
    final data = Map<String, dynamic>.from(result.data as Map);
    return (data['drivers'] as num?)?.toInt() ?? 0;
  }

  /// Confirms a handover. Drivers pass the scanned or typed [code], or
  /// [withoutCode] with a [reason]; the store and the customer confirm
  /// their own side with neither.
  Future<void> confirm(
    String orderId,
    HandoverStage stage, {
    String? code,
    bool withoutCode = false,
    String? reason,
  }) async {
    await _functions.httpsCallable('confirmOrderHandover').call({
      'orderId': orderId,
      'stage': stage.name,
      if (code != null) 'code': code,
      if (withoutCode) 'withoutCode': true,
      if (reason != null) 'reason': reason,
    });
  }

  /// Reads the code out of a scanned QR link, or a typed six-digit code.
  static String? codeFrom(String scanned, {String? orderId}) {
    final text = scanned.trim();
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (RegExp(r'^\d{6}$').hasMatch(text.replaceAll(' ', ''))) return digits;
    final uri = Uri.tryParse(text);
    final code = uri?.queryParameters['c'];
    if (code == null) return null;
    final scannedOrder = uri?.queryParameters['o'];
    if (orderId != null && scannedOrder != null && scannedOrder != orderId) {
      return null;
    }
    return code;
  }

  /// Records an outside delivery and returns its id.
  Future<String> createDriverJob({
    required String storeName,
    String customerName = '',
    String note = '',
  }) async {
    final result = await _functions.httpsCallable('createDriverJob').call({
      'storeName': storeName,
      'customerName': customerName,
      'note': note,
    });
    return (result.data as Map)['jobId'] as String;
  }

  Stream<List<DriverJob>> watchDriverJobs(String driverId) {
    return _firestore
        .collection('driverJobs')
        .where('driverId', isEqualTo: driverId)
        .snapshots()
        .map((snapshot) {
          final jobs = snapshot.docs.map(DriverJob.fromDoc).toList();
          jobs.sort(
            (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
              a.createdAt ?? DateTime(2100),
            ),
          );
          return jobs;
        });
  }

  /// A short, readable message for a failed call.
  static String errorMessage(Object error) {
    if (error is FirebaseFunctionsException) {
      return error.message ?? error.code;
    }
    return error.toString();
  }
}
