import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';


class AddressesProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  
  List<Address> _addresses = [];
  bool _isLoading = false;
  String? _error;

  List<Address> get addresses => _addresses;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Load user's addresses
  Future<void> loadAddresses(String userId) async {
    _setLoading(true);
    _clearError();

    try {
      // Load addresses from Firestore
      _addresses = await AddressService.getUserAddresses(userId);
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }


  // Add new address
  Future<void> addAddress(String userId, Address address) async {
    _setLoading(true);
    _clearError();

    try {
      // If this is the first address, make it default
      if (_addresses.isEmpty) {
        address = address.copyWith(isDefault: true);
      }

      final addressId = await AddressService.addAddress(userId, address);
      if (addressId != null) {
        // Reload addresses to get the updated list
        await loadAddresses(userId);
      } else {
        _setError('Failed to add address');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // Update address
  Future<void> updateAddress(String userId, Address address) async {
    _setLoading(true);
    _clearError();

    try {
      final success = await AddressService.updateAddress(userId, address);
      if (success) {
        // Reload addresses to get the updated list
        await loadAddresses(userId);
      } else {
        _setError('Failed to update address');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // Delete address
  Future<void> deleteAddress(String userId, String addressId) async {
    _setLoading(true);
    _clearError();

    try {
      final success = await AddressService.deleteAddress(userId, addressId);
      if (success) {
        // Reload addresses to get the updated list
        await loadAddresses(userId);
      } else {
        _setError('Failed to delete address');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // Set default address
  Future<void> setDefaultAddress(String userId, String addressId) async {
    _setLoading(true);
    _clearError();

    try {
      final success = await AddressService.setDefaultAddress(userId, addressId);
      if (success) {
        // Reload addresses to get the updated list
        await loadAddresses(userId);
      } else {
        _setError('Failed to set default address');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // Get default address
  Address? get defaultAddress {
    try {
      return _addresses.firstWhere((addr) => addr.isDefault);
    } catch (e) {
      return _addresses.isNotEmpty ? _addresses.first : null;
    }
  }

  // Clear hardcoded addresses
  Future<void> clearHardcodedAddresses(String userId) async {
    _setLoading(true);
    _clearError();

    try {
      final success = await AddressService.clearHardcodedAddresses(userId);
      if (success) {
        // Reload addresses to get the updated list
        await loadAddresses(userId);
      } else {
        _setError('Failed to clear hardcoded addresses');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }
}
