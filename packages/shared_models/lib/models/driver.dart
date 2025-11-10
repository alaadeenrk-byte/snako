import 'package:cloud_firestore/cloud_firestore.dart';

enum DriverStatus {
  offline,
  available,
  busy,
  onDelivery,
}

class Driver {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String? profileImageUrl;
  final String vehicleType;
  final String licenseNumber;
  final DriverStatus status;
  final GeoPoint? currentLocation;
  final double rating;
  final int totalDeliveries;
  final bool isVerified;
  final bool isActive;
  final bool isLocationSharingEnabled;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Driver({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.profileImageUrl,
    required this.vehicleType,
    required this.licenseNumber,
    this.status = DriverStatus.offline,
    this.currentLocation,
    this.rating = 0.0,
    this.totalDeliveries = 0,
    this.isVerified = false,
    this.isActive = true,
    this.isLocationSharingEnabled = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Driver.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Driver(
      id: doc.id,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      phone: data['phone'] ?? '',
      profileImageUrl: data['profileImageUrl'],
      vehicleType: data['vehicleType'] ?? '',
      licenseNumber: data['licenseNumber'] ?? '',
      status: DriverStatus.values.firstWhere(
        (e) => e.toString() == 'DriverStatus.${data['status']}',
        orElse: () => DriverStatus.offline,
      ),
      currentLocation: data['currentLocation'] as GeoPoint?,
      rating: (data['rating'] ?? 0.0).toDouble(),
      totalDeliveries: data['totalDeliveries'] ?? 0,
      isVerified: data['isVerified'] ?? false,
      isActive: data['isActive'] ?? true,
      isLocationSharingEnabled: data['isLocationSharingEnabled'] ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'profileImageUrl': profileImageUrl,
      'vehicleType': vehicleType,
      'licenseNumber': licenseNumber,
      'status': status.toString().split('.').last,
      'currentLocation': currentLocation,
      'rating': rating,
      'totalDeliveries': totalDeliveries,
      'isVerified': isVerified,
      'isActive': isActive,
      'isLocationSharingEnabled': isLocationSharingEnabled,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  Driver copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? profileImageUrl,
    String? vehicleType,
    String? licenseNumber,
    DriverStatus? status,
    GeoPoint? currentLocation,
    double? rating,
    int? totalDeliveries,
    bool? isVerified,
    bool? isActive,
    bool? isLocationSharingEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Driver(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      vehicleType: vehicleType ?? this.vehicleType,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      status: status ?? this.status,
      currentLocation: currentLocation ?? this.currentLocation,
      rating: rating ?? this.rating,
      totalDeliveries: totalDeliveries ?? this.totalDeliveries,
      isVerified: isVerified ?? this.isVerified,
      isActive: isActive ?? this.isActive,
      isLocationSharingEnabled: isLocationSharingEnabled ?? this.isLocationSharingEnabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}













