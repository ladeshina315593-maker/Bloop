
import 'package:flutter/foundation.dart';

class ChatData extends ChangeNotifier {
  ChatData._();

  static final ChatData instance = ChatData._();

  final List<Map<String, dynamic>> groups = [];

  final Map<String, List<Map<String, dynamic>>> _groupMessages = {};

  final Map<String, List<Map<String, dynamic>>> _directMessages = {};

  final Map<String, Map<String, dynamic>> directConversationData = {};

  static const Set<String> validMessageStatuses = {
    'sent',
    'delivered',
    'read',
  };

  String addGroup({
    required String name,
    required List<String> members,
  }) {
    final now = DateTime.now();
    final id = now.microsecondsSinceEpoch.toString();

    groups.insert(0, {
      'id': id,
      'name': name,
      'members': List<String>.from(members),
      'message': 'Group created',
      'time': 'Now',
      'lastUpdated': now,
      'unread': 0,
      'avatar': 'G',
      'isGroup': true,
    });

    _groupMessages[id] = [
      {
        'sender': 'Olivia Smith',
        'text': 'Welcome everyone! 🎉',
        'time': '10:30',
        'createdAt': now.subtract(const Duration(minutes: 2)),
        'isMe': false,
        'status': 'read',
      },
      {
        'sender': 'You',
        'text': 'Happy to be here!',
        'time': '10:32',
        'createdAt': now.subtract(const Duration(minutes: 1)),
        'isMe': true,
        'status': 'sent',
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

    final now = DateTime.now();

    messages.add({
      'sender': sender,
      'text': text,
      'time': time,
      'createdAt': now,
      'isMe': isMe,
      'status': isMe ? 'sent' : 'read',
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

    final now = DateTime.now();

    groups[index]['message'] = message;
    groups[index]['time'] = 'Now';
    groups[index]['lastUpdated'] = now;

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

    final now = DateTime.now();

    messages.add({
      'text': text,
      'isMe': isMe,
      'time': time,
      'createdAt': now,
      'status': isMe ? 'sent' : 'read',
    });

    final existing =
        directConversationData[conversationId] ?? {};

    final currentUnread = existing['unread'] as int? ?? 0;

    directConversationData[conversationId] = {
      ...existing,
      'message': text,
      'time': time,
      'lastUpdated': now,
      'unread': isMe ? currentUnread : currentUnread + 1,
    };

    notifyListeners();
  }

  void markDirectConversationRead(String conversationId) {
    final existing = directConversationData[conversationId] ?? {};

    directConversationData[conversationId] = {
      ...existing,
      'unread': 0,
    };

    notifyListeners();
  }

  void updateMessageStatus({
    required String conversationId,
    required int messageIndex,
    required String status,
  }) {
    if (!validMessageStatuses.contains(status)) return;

    final messages = _directMessages[conversationId];

    if (messages == null ||
        messageIndex < 0 ||
        messageIndex >= messages.length) {
      return;
    }

    final message = messages[messageIndex];

    // Only messages sent by the current user have outgoing receipts.
    if (message['isMe'] != true) return;

    message['status'] = status;

    notifyListeners();
  }

  void markDirectMessageDelivered({
    required String conversationId,
    required int messageIndex,
  }) {
    updateMessageStatus(
      conversationId: conversationId,
      messageIndex: messageIndex,
      status: 'delivered',
    );
  }

  void markDirectMessageRead({
    required String conversationId,
    required int messageIndex,
  }) {
    updateMessageStatus(
      conversationId: conversationId,
      messageIndex: messageIndex,
      status: 'read',
    );
  }
}
