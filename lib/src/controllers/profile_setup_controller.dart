
import 'dart:io';

import '../models/profile_model.dart';
import '../repositories/profile_repository.dart';
import '../services/storage_service.dart';

class ProfileSetupController {
  final ProfileRepository _profileRepository;
  final StorageService _storageService;

  ProfileSetupController({
    ProfileRepository? profileRepository,
    StorageService? storageService,
  })  : _profileRepository =
            profileRepository ?? ProfileRepository(),
        _storageService = storageService ?? StorageService();

  Future<bool> checkUsernameAvailability(String username) {
    return _profileRepository.isUsernameAvailable(username);
  }

  Future<ProfileModel> createProfile({
    required String uid,
    required String fullName,
    required String username,
    required String country,
    String countryFlag = '',
    String countryPhoneCode = '',
    String bio = '',
    File? profilePicture,
    File? backgroundImage,
    String frameId = 'classic_silver',
    String backgroundStyle = 'default',
  }) async {
    if (fullName.trim().length < 2) {
      throw ArgumentError('Full name must contain at least 2 characters.');
    }

    final normalizedUsername =
        username.trim().toLowerCase().replaceFirst('@', '');

    if (!RegExp(r'^[a-z0-9_]{3,20}$')
        .hasMatch(normalizedUsername)) {
      throw ArgumentError(
        'Username must be 3–20 characters and contain only '
        'letters, numbers, or underscores.',
      );
    }

    final isAvailable =
        await checkUsernameAvailability(normalizedUsername);

    if (!isAvailable) {
      throw StateError('This username is already taken.');
    }

    String? profilePictureUrl;
    String? backgroundUrl;

    if (profilePicture != null) {
      profilePictureUrl =
          await _storageService.uploadProfilePicture(
        uid: uid,
        image: profilePicture,
      );
    }

    if (backgroundImage != null) {
      backgroundUrl = await _storageService.uploadBackground(
        uid: uid,
        image: backgroundImage,
      );
    }

    final profile = ProfileModel(
      uid: uid,
      fullName: fullName.trim(),
      username: normalizedUsername,
      country: country,
      countryFlag: countryFlag,
      countryPhoneCode: countryPhoneCode,
      bio: bio.trim(),
      profilePictureUrl: profilePictureUrl,
      backgroundUrl: backgroundUrl,
      frameId: frameId,
      backgroundStyle: backgroundStyle,
      createdAt: DateTime.now(),
    );

    await _profileRepository.saveProfile(profile);

    return profile;
  }
}
