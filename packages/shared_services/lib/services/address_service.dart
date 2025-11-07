import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart';

class AddressService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get user's addresses
  static Future<List<Address>> getUserAddresses(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .orderBy('createdAt', descending: true)
          .get();

      final addresses = snapshot.docs.map((doc) {
        final data = doc.data();
        return Address(
          id: doc.id,
          title: data['title'] ?? '',
          address: data['address'] ?? '',
          latitude: (data['latitude'] ?? 0.0).toDouble(),
          longitude: (data['longitude'] ?? 0.0).toDouble(),
          isDefault: data['isDefault'] ?? false,
          createdAt: (data['createdAt'] as Timestamp).toDate(),
          updatedAt: (data['updatedAt'] as Timestamp).toDate(),
        );
      }).toList();

      print('Found ${addresses.length} addresses for user: $userId');
      return addresses;
    } catch (e) {
      print('Error getting user addresses: $e');
      return [];
    }
  }

  /// Add new address
  static Future<String?> addAddress(String userId, Address address) async {
    try {
      // If this is the first address or marked as default, make it default
      if (address.isDefault) {
        await _clearDefaultAddresses(userId);
      }

      final docRef = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .add({
        'title': address.title,
        'address': address.address,
        'latitude': address.latitude,
        'longitude': address.longitude,
        'isDefault': address.isDefault,
        'createdAt': Timestamp.fromDate(address.createdAt),
        'updatedAt': Timestamp.fromDate(address.updatedAt),
      });

      print('Address added successfully with ID: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      print('Error adding address: $e');
      return null;
    }
  }

  /// Update address
  static Future<bool> updateAddress(String userId, Address address) async {
    try {
      // If this address is being set as default, clear other defaults
      if (address.isDefault) {
        await _clearDefaultAddresses(userId);
      }

      await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .doc(address.id)
          .update({
        'title': address.title,
        'address': address.address,
        'latitude': address.latitude,
        'longitude': address.longitude,
        'isDefault': address.isDefault,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return true;
    } catch (e) {
      print('Error updating address: $e');
      return false;
    }
  }

  /// Delete address
  static Future<bool> deleteAddress(String userId, String addressId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .doc(addressId)
          .delete();

      return true;
    } catch (e) {
      print('Error deleting address: $e');
      return false;
    }
  }

  /// Set default address
  static Future<bool> setDefaultAddress(String userId, String addressId) async {
    try {
      // Clear all default flags
      await _clearDefaultAddresses(userId);

      // Set this address as default
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .doc(addressId)
          .update({
        'isDefault': true,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return true;
    } catch (e) {
      print('Error setting default address: $e');
      return false;
    }
  }

  /// Clear all default addresses
  static Future<void> _clearDefaultAddresses(String userId) async {
    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('addresses')
        .where('isDefault', isEqualTo: true)
        .get();

    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {
        'isDefault': false,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    }
    await batch.commit();
  }

  /// Get default address
  static Future<Address?> getDefaultAddress(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .where('isDefault', isEqualTo: true)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        final data = doc.data();
        return Address(
          id: doc.id,
          title: data['title'] ?? '',
          address: data['address'] ?? '',
          latitude: (data['latitude'] ?? 0.0).toDouble(),
          longitude: (data['longitude'] ?? 0.0).toDouble(),
          isDefault: data['isDefault'] ?? false,
          createdAt: (data['createdAt'] as Timestamp).toDate(),
          updatedAt: (data['updatedAt'] as Timestamp).toDate(),
        );
      }
      return null;
    } catch (e) {
      print('Error getting default address: $e');
      return null;
    }
  }

  /// Clear all hardcoded addresses (for cleanup)
  static Future<bool> clearAllAddresses(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .get();

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      return true;
    } catch (e) {
      print('Error clearing addresses: $e');
      return false;
    }
  }

  /// Clear hardcoded addresses only (Home, Work, University)
  static Future<bool> clearHardcodedAddresses(String userId) async {
    try {
      final hardcodedTitles = ['Home', 'Work', 'University'];
      final hardcodedAddresses = [
        'Váci utca 1, 1052 Budapest, Hungary',
        'Andrássy út 12, 1061 Budapest, Hungary',
        'Egyetem tér 1-3, 1053 Budapest, Hungary'
      ];

      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .get();

      final batch = _firestore.batch();
      bool hasHardcoded = false;
      
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final title = data['title'] ?? '';
        final address = data['address'] ?? '';
        
        // Delete if it matches hardcoded data
        if (hardcodedTitles.contains(title) || hardcodedAddresses.contains(address)) {
          batch.delete(doc.reference);
          hasHardcoded = true;
        }
      }
      
      if (hasHardcoded) {
        await batch.commit();
        print('Cleared hardcoded addresses for user: $userId');
      }
      
      return true;
    } catch (e) {
      print('Error clearing hardcoded addresses: $e');
      return false;
    }
  }
}
