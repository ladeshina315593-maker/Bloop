
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage;

  StorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  Future<String> uploadProfilePicture({
    required String uid,
    required File image,
  }) async {
    return _uploadImage(
      path: 'users/$uid/profile/pictures/profile.jpg',
      image: image,
    );
  }

  Future<String> uploadBackground({
    required String uid,
    required File image,
  }) async {
    return _uploadImage(
      path: 'users/$uid/profile/backgrounds/background.jpg',
      image: image,
    );
  }

  Future<String> uploadFrame({
    required String uid,
    required File image,
  }) async {
    return _uploadImage(
      path: 'users/$uid/profile/frames/frame.png',
      image: image,
    );
  }

  Future<String> _uploadImage({
    required String path,
    required File image,
  }) async {
    if (!await image.exists()) {
      throw Exception('The selected image does not exist.');
    }

    final extension = path.split('.').last.toLowerCase();

    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => 'application/octet-stream',
    };

    final reference = _storage.ref().child(path);

    final metadata = SettableMetadata(
      contentType: contentType,
    );

    final snapshot = await reference.putFile(image, metadata);

    return snapshot.ref.getDownloadURL();
  }

  Future<void> deleteFile(String path) async {
    await _storage.ref().child(path).delete();
  }
}
