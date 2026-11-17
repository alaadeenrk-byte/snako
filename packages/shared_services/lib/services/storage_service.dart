import 'package:cross_file/cross_file.dart';
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Upload an image picked with image_picker. Uploads raw bytes (putFile and
  // dart:io files do not exist on the web) with an image/* content type, which
  // storage.rules require.
  Future<String> uploadImage({
    required XFile imageFile,
    required String folder,
    String? fileName,
  }) async {
    try {
      final contentType = _imageContentType(imageFile);
      final extension = contentType.split('/').last.replaceAll('jpeg', 'jpg');
      final String finalFileName =
          fileName ?? '${DateTime.now().millisecondsSinceEpoch}.$extension';

      final Reference ref = _storage.ref().child(folder).child(finalFileName);
      final TaskSnapshot snapshot = await ref.putData(
        await imageFile.readAsBytes(),
        SettableMetadata(contentType: contentType),
      );
      return await snapshot.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      if (e.code == 'unauthorized') {
        throw Exception('Upload refused: images must be under 5 MB.');
      }
      throw Exception('Failed to upload image: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to upload image: $e');
    }
  }

  static String _imageContentType(XFile file) {
    final mime = file.mimeType;
    if (mime != null && mime.startsWith('image/')) return mime;
    final name = file.name.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    if (name.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  // Upload menu item image
  Future<String> uploadMenuItemImage({
    required XFile imageFile,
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
    required XFile imageFile,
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
    required XFile imageFile,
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
