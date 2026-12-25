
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

  static const Set<String> validAttachmentTypes = {
    'image',
    'video',
    'voice',
    'sticker',
    'location',
    'file',
  };

  String _createMessageId() {
    return '${DateTime.now().microsecondsSinceEpoch}_${UniqueKey()}';
  }

  Map<String, dynamic> _createMessage({
    required String sender,
    required String text,
    required String time,
    required bool isMe,
    String? replyToId,
    String? replyToText,
    String? attachmentType,
    String? attachmentUrl,
  }) {
    final now = DateTime.now();

    return {
      'id': _createMessageId(),
      'sender': sender,
      'text': text,
      'time': time,
      'createdAt': now,
      'updatedAt': null,
      'isMe': isMe,
      'status': isMe ? 'sent' : 'read',
      'replyToId': replyToId,
      'replyToText': replyToText,
      'attachmentType': attachmentType,
      'attachmentUrl': attachmentUrl,
      'isEdited': false,
      'isDeleted': false,
    };
  }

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
        ..._createMessage(
          sender: 'Olivia Smith',
          text: 'Welcome everyone! 🎉',
          time: '10:30',
          isMe: false,
        ),
        'createdAt': now.subtract(const Duration(minutes: 2)),
      },
      {
        ..._createMessage(
          sender: 'You',
          text: 'Happy to be here!',
          time: '10:32',
          isMe: true,
        ),
        'createdAt': now.subtract(const Duration(minutes: 1)),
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
    String? replyToId,
    String? replyToText,
    String? attachmentType,
    String? attachmentUrl,
  }) {
    final messages = _groupMessages[groupId];

    if (messages == null) return;

    if (text.trim().isEmpty &&
        (attachmentType == null || attachmentUrl == null)) {
      return;
    }

    if (attachmentType != null &&
        !validAttachmentTypes.contains(attachmentType)) {
      return;
    }

    messages.add(
      _createMessage(
        sender: sender,
        text: text.trim(),
        time: time,
        isMe: isMe,
        replyToId: replyToId,
        replyToText: replyToText,
        attachmentType: attachmentType,
        attachmentUrl: attachmentUrl,
      ),
    );

    updateGroupPreview(
      groupId: groupId,
      message: text.trim().isEmpty ? 'Attachment' : text.trim(),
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
    String? replyToId,
    String? replyToText,
    String? attachmentType,
    String? attachmentUrl,
  }) {
    if (text.trim().isEmpty &&
        (attachmentType == null || attachmentUrl == null)) {
      return;
    }

    if (attachmentType != null &&
        !validAttachmentTypes.contains(attachmentType)) {
      return;
    }

    final messages = _directMessages.putIfAbsent(
      conversationId,
      () => [],
    );

    final now = DateTime.now();

    messages.add(
      _createMessage(
        sender: isMe ? 'You' : '',
        text: text.trim(),
        time: time,
        isMe: isMe,
        replyToId: replyToId,
        replyToText: replyToText,
        attachmentType: attachmentType,
        attachmentUrl: attachmentUrl,
      ),
    );

    final existing =
        directConversationData[conversationId] ?? {};

    final currentUnread = existing['unread'] as int? ?? 0;

    directConversationData[conversationId] = {
      ...existing,
      'message': text.trim().isEmpty ? 'Attachment' : text.trim(),
      'time': time,
      'lastUpdated': now,
      'unread': isMe ? currentUnread : currentUnread + 1,
    };

    notifyListeners();
  }

  bool editDirectMessage({
    required String conversationId,
    required String messageId,
    required String newText,
  }) {
    final text = newText.trim();

    if (text.isEmpty) return false;

    final messages = _directMessages[conversationId];

    if (messages == null) return false;

    final index = messages.indexWhere(
      (message) => message['id'] == messageId,
    );

    if (index == -1) return false;

    final message = messages[index];

    if (message['isMe'] != true ||
        message['isDeleted'] == true) {
      return false;
    }

    message['text'] = text;
    message['isEdited'] = true;
    message['updatedAt'] = DateTime.now();

    _updateDirectPreview(conversationId);

    notifyListeners();
    return true;
  }

  bool deleteDirectMessage({
    required String conversationId,
    required String messageId,
  }) {
    final messages = _directMessages[conversationId];

    if (messages == null) return false;

    final index = messages.indexWhere(
      (message) => message['id'] == messageId,
    );

    if (index == -1) return false;

    final message = messages[index];

    if (message['isMe'] != true) return false;

    message['text'] = 'This message was deleted';
    message['attachmentType'] = null;
    message['attachmentUrl'] = null;
    message['isDeleted'] = true;
    message['updatedAt'] = DateTime.now();

    _updateDirectPreview(conversationId);

    notifyListeners();
    return true;
  }

  bool editGroupMessage({
    required String groupId,
    required String messageId,
    required String newText,
  }) {
    final text = newText.trim();

    if (text.isEmpty) return false;

    final messages = _groupMessages[groupId];

    if (messages == null) return false;

    final index = messages.indexWhere(
      (message) => message['id'] == messageId,
    );

    if (index == -1) return false;

    final message = messages[index];

    if (message['isMe'] != true ||
        message['isDeleted'] == true) {
      return false;
    }

    message['text'] = text;
    message['isEdited'] = true;
    message['updatedAt'] = DateTime.now();

    _updateGroupPreviewFromMessages(groupId);

    notifyListeners();
    return true;
  }

  bool deleteGroupMessage({
    required String groupId,
    required String messageId,
  }) {
    final messages = _groupMessages[groupId];

    if (messages == null) return false;

    final index = messages.indexWhere(
      (message) => message['id'] == messageId,
    );

    if (index == -1) return false;

    final message = messages[index];

    if (message['isMe'] != true) return false;

    message['text'] = 'This message was deleted';
    message['attachmentType'] = null;
    message['attachmentUrl'] = null;
    message['isDeleted'] = true;
    message['updatedAt'] = DateTime.now();

    _updateGroupPreviewFromMessages(groupId);

    notifyListeners();
    return true;
  }

  void _updateDirectPreview(String conversationId) {
    final messages = _directMessages[conversationId];

    if (messages == null || messages.isEmpty) return;

    final lastMessage = messages.last;

    directConversationData[conversationId] = {
      ...?directConversationData[conversationId],
      'message': lastMessage['text'],
      'time': lastMessage['time'],
      'lastUpdated': lastMessage['createdAt'],
    };
  }

  void _updateGroupPreviewFromMessages(String groupId) {
    final messages = _groupMessages[groupId];

    if (messages == null || messages.isEmpty) return;

    final lastMessage = messages.last;

    updateGroupPreview(
      groupId: groupId,
      message: lastMessage['text']?.toString() ?? '',
    );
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
