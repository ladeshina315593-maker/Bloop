
class ProfileStatsModel {
  final int postsCount;
  final int followersCount;
  final int followingCount;

  const ProfileStatsModel({
    this.postsCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'postsCount': postsCount,
      'followersCount': followersCount,
      'followingCount': followingCount,
    };
  }

  factory ProfileStatsModel.fromMap(Map<String, dynamic> map) {
    return ProfileStatsModel(
      postsCount: (map['postsCount'] as num?)?.toInt() ?? 0,
      followersCount:
          (map['followersCount'] as num?)?.toInt() ?? 0,
      followingCount:
          (map['followingCount'] as num?)?.toInt() ?? 0,
    );
  }

  ProfileStatsModel copyWith({
    int? postsCount,
    int? followersCount,
    int? followingCount,
  }) {
    return ProfileStatsModel(
      postsCount: postsCount ?? this.postsCount,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
    );
  }
}
