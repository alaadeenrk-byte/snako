import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';

class SimpleStorageService {
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  // Simple upload method with better error handling
  static Future<String> uploadImage({
    required File imageFile,
    required String folder,
    String? fileName,
  }) async {
    try {
      print('Starting image upload...');
      print('File path: ${imageFile.path}');
      print('File exists: ${imageFile.existsSync()}');
      print('File size: ${await imageFile.length()} bytes');

      // Generate unique filename
      final String finalFileName = fileName ?? 
          '${DateTime.now().millisecondsSinceEpoch}.jpg';
      
      print('Uploading to folder: $folder');
      print('Final filename: $finalFileName');

      // Create reference
      final Reference ref = _storage
          .ref()
          .child(folder)
          .child(finalFileName);

      print('Reference created: ${ref.fullPath}');

      // Upload the file
      print('Starting upload task...');
      final UploadTask uploadTask = ref.putFile(imageFile);
      
      print('Upload task created, waiting for completion...');
      final TaskSnapshot snapshot = await uploadTask;
      
      print('Upload completed, getting download URL...');
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      
      print('Download URL obtained: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('Upload error details: $e');
      print('Error type: ${e.runtimeType}');
      rethrow;
    }
  }

  // Test basic storage connection
  static Future<bool> testConnection() async {
    try {
      print('Testing Firebase Storage connection...');
      final Reference ref = _storage.ref();
      print('Storage reference created successfully');
      
      // Try to get metadata (this will fail if bucket doesn't exist)
      try {
        await ref.getMetadata();
        print('Storage bucket is accessible');
        return true;
      } catch (e) {
        print('Storage bucket test failed: $e');
        return false;
      }
    } catch (e) {
      print('Storage connection test failed: $e');
      return false;
    }
  }

  // Upload menu item image with simplified path
  static Future<String> uploadMenuItemImage({
    required File imageFile,
    required String restaurantId,
    String? itemName,
  }) async {
    final String fileName = itemName != null 
        ? '${itemName.replaceAll(' ', '_').toLowerCase()}_${DateTime.now().millisecondsSinceEpoch}.jpg'
        : 'menu_item_${DateTime.now().millisecondsSinceEpoch}.jpg';
    
    return await uploadImage(
      imageFile: imageFile,
      folder: 'menu_items',
      fileName: fileName,
    );
  }
}
