
import 'package:flutter/foundation.dart';

class ChatData extends ChangeNotifier {
  ChatData._();

  static final ChatData instance = ChatData._();

  final List<Map<String, dynamic>> groups = [];

  final Map<String, List<Map<String, dynamic>>> _groupMessages = {};

  final Map<String, List<Map<String, dynamic>>> _directMessages = {};

  final Map<String, Map<String, dynamic>> directConversationData = {};

  String addGroup({
    required String name,
    required List<String> members,
  }) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();

    groups.insert(0, {
      'id': id,
      'name': name,
      'members': List<String>.from(members),
      'message': 'Group created',
      'time': 'Now',
      'unread': 0,
      'avatar': 'G',
      'isGroup': true,
    });

    _groupMessages[id] = [
      {
        'sender': 'Olivia Smith',
        'text': 'Welcome everyone! 🎉',
        'time': '10:30',
        'isMe': false,
      },
      {
        'sender': 'You',
        'text': 'Happy to be here!',
        'time': '10:32',
        'isMe': true,
      },
    ];

    notifyListeners();
    return id;
  }

  List<Map<String, dynamic>> getGroupMessages(String groupId) {
    return List<Map<String, dynamic>>.from(
      _groupMessages[groupId] ?? [],
    );
  }

  void addGroupMessage({
    required String groupId,
    required String sender,
    required String text,
    required String time,
    required bool isMe,
  }) {
    final messages = _groupMessages[groupId];

    if (messages == null) return;

    messages.add({
      'sender': sender,
      'text': text,
      'time': time,
      'isMe': isMe,
    });

    updateGroupPreview(
      groupId: groupId,
      message: text,
    );
  }

  void updateGroupPreview({
    required String groupId,
    required String message,
  }) {
    final index = groups.indexWhere(
      (group) => group['id'] == groupId,
    );

    if (index == -1) return;

    groups[index]['message'] = message;
    groups[index]['time'] = 'Now';

    final group = groups.removeAt(index);
    groups.insert(0, group);

    notifyListeners();
  }

  List<Map<String, dynamic>> getDirectMessages(
    String conversationId,
  ) {
    return List<Map<String, dynamic>>.from(
      _directMessages[conversationId] ?? [],
    );
  }

  void addDirectMessage({
    required String conversationId,
    required String text,
    required String time,
    required bool isMe,
  }) {
    final messages = _directMessages.putIfAbsent(
      conversationId,
      () => [],
    );

    messages.add({
      'text': text,
      'isMe': isMe,
      'time': time,
      'createdAt': DateTime.now(),
    });

    final existing =
        directConversationData[conversationId] ?? {};

    final currentUnread = existing['unread'] as int? ?? 0;

    directConversationData[conversationId] = {
      ...existing,
      'message': text,
      'time': time,
      'lastUpdated': DateTime.now(),
      'unread': isMe ? currentUnread : currentUnread + 1,
    };

    notifyListeners();
  }

  // Clears unread messages when a conversation is opened.
  void markDirectConversationRead(String conversationId) {
    final existing = directConversationData[conversationId] ?? {};

    directConversationData[conversationId] = {
      ...existing,
      'unread': 0,
    };

    notifyListeners();
  }
}
