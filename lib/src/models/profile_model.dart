
class ProfileModel {
  final String uid;
  final String fullName;
  final String username;
  final String country;
  final String countryFlag;
  final String countryPhoneCode;
  final String bio;
  final String? profilePictureUrl;
  final String? backgroundUrl;
  final String frameId;
  final String backgroundStyle;
  final DateTime createdAt;

  const ProfileModel({
    required this.uid,
    required this.fullName,
    required this.username,
    required this.country,
    this.countryFlag = '',
    this.countryPhoneCode = '',
    this.bio = '',
    this.profilePictureUrl,
    this.backgroundUrl,
    this.frameId = 'classic_silver',
    this.backgroundStyle = 'default',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'username': username,
      'country': country,
      'countryFlag': countryFlag,
      'countryPhoneCode': countryPhoneCode,
      'bio': bio,
      'profilePictureUrl': profilePictureUrl,
      'backgroundUrl': backgroundUrl,
      'frameId': frameId,
      'backgroundStyle': backgroundStyle,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    return ProfileModel(
      uid: map['uid'] as String,
      fullName: map['fullName'] as String,
      username: map['username'] as String,
      country: map['country'] as String,
      countryFlag: map['countryFlag'] as String? ?? '',
      countryPhoneCode: map['countryPhoneCode'] as String? ?? '',
      bio: map['bio'] as String? ?? '',
      profilePictureUrl: map['profilePictureUrl'] as String?,
      backgroundUrl: map['backgroundUrl'] as String?,
      frameId: map['frameId'] as String? ?? 'classic_silver',
      backgroundStyle: map['backgroundStyle'] as String? ?? 'default',
      createdAt: DateTime.tryParse(
            map['createdAt'] as String? ?? '',
          ) ??
          DateTime.now(),
    );
  }
}
