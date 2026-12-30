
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

  // The day this person may change their username again.
  // null means they can change it now.
  Future<DateTime?> nextUsernameChange(String uid) async {
    final snapshot = await _users.doc(uid).get();
    return _nextChange(snapshot.data()?['usernameChangedAt']);
  }

  DateTime? _nextChange(Object? changedAt) {
    if (changedAt is! Timestamp) return null;
    final next = changedAt.toDate().add(const Duration(days: 7));
    return next.isAfter(DateTime.now()) ? next : null;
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
        oldUsername = userSnapshot.data()?['username'] as String?;
      }

      final changedAt = userSnapshot.data()?['usernameChangedAt'];
      final changing = oldUsername != null &&
          oldUsername.isNotEmpty &&
          _normalizeUsername(oldUsername) != username;

      if (changing && _nextChange(changedAt) != null) {
        throw StateError('You can only change your username once a week.');
      }

      DocumentSnapshot<Map<String, dynamic>>? oldUsernameSnapshot;
      DocumentReference<Map<String, dynamic>>? oldUsernameRef;

      if (oldUsername != null && oldUsername.isNotEmpty) {
        final normalizedOldUsername =
            _normalizeUsername(oldUsername);

        if (normalizedOldUsername != username) {
          oldUsernameRef = _usernames.doc(normalizedOldUsername);
          oldUsernameSnapshot =
              await transaction.get(oldUsernameRef);
        }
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
        countryFlag: profile.countryFlag,
        countryPhoneCode: profile.countryPhoneCode,
        bio: profile.bio.trim(),
        profilePictureUrl: profile.profilePictureUrl,
        backgroundUrl: profile.backgroundUrl,
        frameId: profile.frameId,
        backgroundStyle: profile.backgroundStyle,
        createdAt: profile.createdAt,
      );

      transaction.set(userRef, {
        ...updatedProfile.toMap(),
        if (changing)
          'usernameChangedAt': FieldValue.serverTimestamp()
        else if (changedAt != null)
          'usernameChangedAt': changedAt,
      });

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

  Future<void> deleteProfile(String uid) async {
    final userRef = _users.doc(uid);

    await _firestore.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userRef);

      if (!userSnapshot.exists) return;

      final username =
          userSnapshot.data()?['username'] as String?;

      if (username != null && username.isNotEmpty) {
        final usernameRef =
            _usernames.doc(_normalizeUsername(username));

        final usernameSnapshot =
            await transaction.get(usernameRef);

        if (usernameSnapshot.exists &&
            usernameSnapshot.data()?['uid'] == uid) {
          transaction.delete(usernameRef);
        }
      }

      transaction.delete(userRef);
    });
  }
}
