
class PostModel {
  final String postId;
  final String authorId;
  final String authorUsername;
  final String? authorProfilePictureUrl;
  final String? authorFrameId;
  final String? imageUrl;
  final String caption;
  final List<String> likes;
  final int commentsCount;
  final DateTime createdAt;

  const PostModel({
    required this.postId,
    required this.authorId,
    required this.authorUsername,
    this.authorProfilePictureUrl,
    this.authorFrameId,
    this.imageUrl,
    this.caption = '',
    this.likes = const [],
    this.commentsCount = 0,
    required this.createdAt,
  });

  int get likesCount => likes.length;

  bool isLikedBy(String uid) {
    return likes.contains(uid);
  }

  Map<String, dynamic> toMap() {
    return {
      'postId': postId,
      'authorId': authorId,
      'authorUsername': authorUsername,
      'authorProfilePictureUrl': authorProfilePictureUrl,
      'authorFrameId': authorFrameId,
      'imageUrl': imageUrl,
      'caption': caption,
      'likes': likes,
      'commentsCount': commentsCount,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory PostModel.fromMap(Map<String, dynamic> map) {
    return PostModel(
      postId: map['postId'] as String,
      authorId: map['authorId'] as String,
      authorUsername: map['authorUsername'] as String,
      authorProfilePictureUrl:
          map['authorProfilePictureUrl'] as String?,
      authorFrameId: map['authorFrameId'] as String?,
      imageUrl: map['imageUrl'] as String?,
      caption: map['caption'] as String? ?? '',
      likes: List<String>.from(map['likes'] ?? const []),
      commentsCount: (map['commentsCount'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(
            map['createdAt'] as String? ?? '',
          ) ??
          DateTime.now(),
    );
  }

  PostModel copyWith({
    String? caption,
    String? imageUrl,
    List<String>? likes,
    int? commentsCount,
  }) {
    return PostModel(
      postId: postId,
      authorId: authorId,
      authorUsername: authorUsername,
      authorProfilePictureUrl: authorProfilePictureUrl,
      authorFrameId: authorFrameId,
      imageUrl: imageUrl ?? this.imageUrl,
      caption: caption ?? this.caption,
      likes: likes ?? this.likes,
      commentsCount: commentsCount ?? this.commentsCount,
      createdAt: createdAt,
    );
  }
}
