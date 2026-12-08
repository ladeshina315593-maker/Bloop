import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/profile_model.dart';

class ProfileRepository {
  final FirebaseFirestore _firestore;

  ProfileRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _usernames =>
      _firestore.collection('usernames');

  String _normalizeUsername(String username) {
    return username.trim().toLowerCase().replaceFirst('@', '');
  }

  bool _isValidUsername(String username) {
    return RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(username);
  }

  Future<bool> isUsernameAvailable(String username) async {
    final normalized = _normalizeUsername(username);

    if (!_isValidUsername(normalized)) {
      return false;
    }

    final document = await _usernames.doc(normalized).get();
    return !document.exists;
  }

  Future<void> saveProfile(ProfileModel profile) async {
    final username = _normalizeUsername(profile.username);

    if (!_isValidUsername(username)) {
      throw ArgumentError(
        'Username must be 3–20 characters and contain only '
        'letters, numbers, or underscores.',
      );
    }

    final userRef = _users.doc(profile.uid);
    final usernameRef = _usernames.doc(username);

    await _firestore.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userRef);
      final usernameSnapshot = await transaction.get(usernameRef);

      String? oldUsername;

      if (userSnapshot.exists) {
        final oldData = userSnapshot.data();
        oldUsername = oldData?['username'] as String?;
      }

      DocumentSnapshot<Map<String, dynamic>>? oldUsernameSnapshot;
      DocumentReference<Map<String, dynamic>>? oldUsernameRef;

      if (oldUsername != null &&
          oldUsername.isNotEmpty &&
          oldUsername != username) {
        oldUsernameRef = _usernames.doc(oldUsername);
        oldUsernameSnapshot = await transaction.get(oldUsernameRef);
      }

      if (usernameSnapshot.exists) {
        final existingUid = usernameSnapshot.data()?['uid'];

        if (existingUid != profile.uid) {
          throw StateError('This username is already taken.');
        }
      }

      if (oldUsernameRef != null &&
          oldUsernameSnapshot != null &&
          oldUsernameSnapshot.exists &&
          oldUsernameSnapshot.data()?['uid'] == profile.uid) {
        transaction.delete(oldUsernameRef);
      }

      final updatedProfile = ProfileModel(
        uid: profile.uid,
        fullName: profile.fullName.trim(),
        username: username,
        country: profile.country,
        bio: profile.bio.trim(),
        profilePictureUrl: profile.profilePictureUrl,
        backgroundUrl: profile.backgroundUrl,
        frameId: profile.frameId,
        createdAt: profile.createdAt,
      );

      transaction.set(userRef, updatedProfile.toMap());
      transaction.set(usernameRef, {
        'uid': profile.uid,
        'username': username,
      });
    });
  }

  Future<ProfileModel?> getProfile(String uid) async {
    final snapshot = await _users.doc(uid).get();

    if (!snapshot.exists || snapshot.data() == null) {
      return null;
    }

    return ProfileModel.fromMap(snapshot.data()!);
  }
}
