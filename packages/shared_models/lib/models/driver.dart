import 'package:cloud_firestore/cloud_firestore.dart';

import 'opening_hours.dart';

enum DriverStatus {
  offline,
  available,
  busy,
  onDelivery,
}

/// How a driver goes online: by hand only, or by weekly work hours that the
/// driver can still override by hand until the next shift change.
enum AvailabilityMode { manual, scheduled }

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
  final AvailabilityMode availabilityMode;
  /// Weekly work hours (Algeria time), used in [AvailabilityMode.scheduled].
  final WeeklyHours? workHours;
  /// In manual mode, the driver went offline and stays offline until they
  /// go online again.
  final bool manualOffline;
  /// In scheduled mode, a manual online/offline choice that beats the work
  /// hours until [overrideUntil], the next shift change.
  final bool? overrideOnline;
  final DateTime? overrideUntil;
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
    this.availabilityMode = AvailabilityMode.manual,
    this.workHours,
    this.manualOffline = false,
    this.overrideOnline,
    this.overrideUntil,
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
      availabilityMode:
          data['availabilityMode'] == 'scheduled'
              ? AvailabilityMode.scheduled
              : AvailabilityMode.manual,
      workHours:
          data['workHours'] is Map
              ? WeeklyHours.fromMap(
                Map<String, dynamic>.from(data['workHours'] as Map),
              )
              : null,
      manualOffline: data['manualOffline'] == true,
      overrideOnline: data['overrideOnline'] as bool?,
      overrideUntil: (data['overrideUntil'] as Timestamp?)?.toDate(),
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
      'availabilityMode': availabilityMode.name,
      if (workHours != null) 'workHours': workHours!.toMap(),
      'manualOffline': manualOffline,
      'overrideOnline': overrideOnline,
      'overrideUntil':
          overrideUntil == null ? null : Timestamp.fromDate(overrideUntil!),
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
    AvailabilityMode? availabilityMode,
    WeeklyHours? workHours,
    bool? manualOffline,
    bool? overrideOnline,
    DateTime? overrideUntil,
    bool clearOverride = false,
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
      availabilityMode: availabilityMode ?? this.availabilityMode,
      workHours: workHours ?? this.workHours,
      manualOffline: manualOffline ?? this.manualOffline,
      overrideOnline:
          clearOverride ? null : overrideOnline ?? this.overrideOnline,
      overrideUntil: clearOverride ? null : overrideUntil ?? this.overrideUntil,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isScheduled =>
      availabilityMode == AvailabilityMode.scheduled && workHours != null;

  /// Whether a manual choice currently beats the work hours.
  bool hasOverrideAt(DateTime now) =>
      isScheduled &&
      overrideOnline != null &&
      overrideUntil != null &&
      overrideUntil!.isAfter(now);

  /// Whether the driver wants to take orders at [now]: in scheduled mode by
  /// the work hours unless overridden, otherwise until they go offline.
  bool wantsToWork(DateTime now) {
    if (isScheduled) {
      if (hasOverrideAt(now)) return overrideOnline!;
      return workHours!.isOpenAt(now.toUtc().add(const Duration(hours: 1)));
    }
    return !manualOffline;
  }
}













