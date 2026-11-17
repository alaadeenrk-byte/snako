import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class AffiliateMember {
  final String referralCode;
  final int memberNumber;
  final int pendingRegistrations;
  final int approvedRegistrations;
  final int approvedRestaurants;
  final int approvedDrivers;

  const AffiliateMember({
    required this.referralCode,
    required this.memberNumber,
    required this.pendingRegistrations,
    required this.approvedRegistrations,
    required this.approvedRestaurants,
    required this.approvedDrivers,
  });

  factory AffiliateMember.fromMap(Map<String, dynamic> data) {
    return AffiliateMember(
      referralCode: data['referralCode'] as String,
      memberNumber: (data['memberNumber'] as num).toInt(),
      pendingRegistrations: (data['pendingRegistrations'] as num? ?? 0).toInt(),
      approvedRegistrations:
          (data['approvedRegistrations'] as num? ?? 0).toInt(),
      approvedRestaurants: (data['approvedRestaurants'] as num? ?? 0).toInt(),
      approvedDrivers: (data['approvedDrivers'] as num? ?? 0).toInt(),
    );
  }
}

class AffiliateProgramService {
  AffiliateProgramService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _functions =
           functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  Stream<AffiliateMember?> watchMember(String userId) {
    return _firestore
        .collection('affiliateMembers')
        .doc(userId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          return data == null ? null : AffiliateMember.fromMap(data);
        });
  }

  Future<AffiliateMember?> getMember(String userId) async {
    final snapshot =
        await _firestore.collection('affiliateMembers').doc(userId).get();
    final data = snapshot.data();
    return data == null ? null : AffiliateMember.fromMap(data);
  }

  Future<void> joinProgram() async {
    try {
      await _functions.httpsCallable('joinAffiliateProgram').call();
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'resource-exhausted') {
        throw AffiliateProgramException(
          'The first 1,000 affiliate places have been filled.',
        );
      }
      if (error.code == 'failed-precondition') {
        throw AffiliateProgramException(
          'Only customer and driver accounts can join the affiliate program.',
        );
      }
      rethrow;
    }
  }
}

class AffiliateProgramException implements Exception {
  final String message;

  const AffiliateProgramException(this.message);

  @override
  String toString() => message;
}
