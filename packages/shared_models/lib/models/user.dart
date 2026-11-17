import 'package:cloud_firestore/cloud_firestore.dart';

enum UserType { customer, restaurant, driver }

class User {
  final String id;
  final String email;
  final String name;
  final String phone;
  final UserType userType;
  final String? profileImageUrl;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isActive;
  final bool isApproved;

  /// New accounts must grant location and notification access before entry.
  /// Legacy profiles without this field remain usable.
  final bool permissionSetupComplete;

  /// Drivers only; collected at sign-up so an admin can review them.
  final String? vehicleType;
  final String? licenseNumber;

  /// Set by an admin who declined the account. Read-only for the user.
  final bool isRejected;

  /// Why an admin blocked the account (shown to the user). Read-only.
  final String? blockReason;

  /// How many times an admin has blocked the account (3 = banned).
  final int blockCount;

  const User({
    required this.id,
    required this.email,
    required this.name,
    required this.phone,
    required this.userType,
    this.profileImageUrl,
    required this.createdAt,
    required this.updatedAt,
    this.isActive = true,
    this.isApproved = false,
    this.permissionSetupComplete = true,
    this.vehicleType,
    this.licenseNumber,
    this.isRejected = false,
    this.blockReason,
    this.blockCount = 0,
  });

  factory User.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final userType = UserType.values.firstWhere(
      (e) => e.toString() == 'UserType.${data['userType']}',
      orElse: () => UserType.customer,
    );
    return User(
      id: doc.id,
      email: data['email'] ?? '',
      name: data['name'] ?? '',
      phone: data['phone'] ?? '',
      userType: userType,
      profileImageUrl: data['profileImageUrl'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
      isApproved: data['isApproved'] ?? userType == UserType.customer,
      permissionSetupComplete:
          data.containsKey('permissionSetupComplete')
              ? data['permissionSetupComplete'] == true
              : true,
      vehicleType: data['vehicleType'],
      licenseNumber: data['licenseNumber'],
      isRejected: data['rejected'] == true,
      blockReason: data['blockReason'] as String?,
      blockCount: (data['blockCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'name': name,
      'phone': phone,
      'userType': userType.toString().split('.').last,
      'profileImageUrl': profileImageUrl,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'isActive': isActive,
      'isApproved': isApproved,
      'permissionSetupComplete': permissionSetupComplete,
      if (vehicleType != null) 'vehicleType': vehicleType,
      if (licenseNumber != null) 'licenseNumber': licenseNumber,
    };
  }

  User copyWith({
    String? id,
    String? email,
    String? name,
    String? phone,
    UserType? userType,
    String? profileImageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isActive,
    bool? isApproved,
    bool? permissionSetupComplete,
    String? vehicleType,
    String? licenseNumber,
    bool? isRejected,
    String? blockReason,
    int? blockCount,
  }) {
    return User(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      userType: userType ?? this.userType,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isActive: isActive ?? this.isActive,
      isApproved: isApproved ?? this.isApproved,
      permissionSetupComplete:
          permissionSetupComplete ?? this.permissionSetupComplete,
      vehicleType: vehicleType ?? this.vehicleType,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      isRejected: isRejected ?? this.isRejected,
      blockReason: blockReason ?? this.blockReason,
      blockCount: blockCount ?? this.blockCount,
    );
  }
}
