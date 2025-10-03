import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as path;

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Upload image to Firebase Storage
  Future<String> uploadImage({
    required File imageFile,
    required String folder,
    String? fileName,
  }) async {
    try {
      // Generate unique filename if not provided
      final String finalFileName = fileName ?? 
          '${DateTime.now().millisecondsSinceEpoch}_${path.basename(imageFile.path)}';
      
      // Create reference to the file location
      final Reference ref = _storage
          .ref()
          .child(folder)
          .child(finalFileName);

      // Upload the file
      final UploadTask uploadTask = ref.putFile(imageFile);
      final TaskSnapshot snapshot = await uploadTask;
      
      // Get download URL
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      
      return downloadUrl;
    } catch (e) {
      throw Exception('Failed to upload image: $e');
    }
  }

  // Upload menu item image
  Future<String> uploadMenuItemImage({
    required File imageFile,
    required String restaurantId,
    String? itemName,
  }) async {
    final String fileName = itemName != null 
        ? '${itemName.replaceAll(' ', '_').toLowerCase()}_${DateTime.now().millisecondsSinceEpoch}.jpg'
        : 'menu_item_${DateTime.now().millisecondsSinceEpoch}.jpg';
    
    return await uploadImage(
      imageFile: imageFile,
      folder: 'menu_items/$restaurantId',
      fileName: fileName,
    );
  }

  // Upload restaurant image
  Future<String> uploadRestaurantImage({
    required File imageFile,
    required String restaurantId,
  }) async {
    return await uploadImage(
      imageFile: imageFile,
      folder: 'restaurants/$restaurantId',
      fileName: 'restaurant_image_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
  }

  // Upload user profile image
  Future<String> uploadProfileImage({
    required File imageFile,
    required String userId,
  }) async {
    return await uploadImage(
      imageFile: imageFile,
      folder: 'profiles/$userId',
      fileName: 'profile_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
  }

  // Delete image from Firebase Storage
  Future<void> deleteImage(String imageUrl) async {
    try {
      final Reference ref = _storage.refFromURL(imageUrl);
      await ref.delete();
    } catch (e) {
      throw Exception('Failed to delete image: $e');
    }
  }

  // Get image metadata
  Future<FullMetadata> getImageMetadata(String imageUrl) async {
    try {
      final Reference ref = _storage.refFromURL(imageUrl);
      return await ref.getMetadata();
    } catch (e) {
      throw Exception('Failed to get image metadata: $e');
    }
  }
}
