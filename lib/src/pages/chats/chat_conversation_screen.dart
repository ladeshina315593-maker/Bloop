import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'chat_data.dart';

class ChatConversationScreen extends StatefulWidget {
  final String name;
  final String username;
  final String avatar;

  const ChatConversationScreen({
    super.key,
    required this.name,
    required this.username,
    required this.avatar,
  });

  @override
  State<ChatConversationScreen> createState() =>
      _ChatConversationScreenState();
}

class _ChatConversationScreenState
    extends State<ChatConversationScreen> {
  final TextEditingController messageController =
      TextEditingController();

  final ScrollController scrollController = ScrollController();

  String? replyingToId;
  String? replyingToText;
  String? editingMessageId;

  String get conversationId => widget.username.toLowerCase();

  List<Map<String, dynamic>> get messages {
    return ChatData.instance.getDirectMessages(conversationId);
  }

  @override
  void initState() {
    super.initState();

    if (messages.isEmpty) {
      ChatData.instance.addDirectMessage(
        conversationId: conversationId,
        text: 'Hey! How are you doing?',
        time: '9:30 AM',
        isMe: false,
      );

      ChatData.instance.addDirectMessage(
        conversationId: conversationId,
        text: 'I am doing great! How about you?',
        time: '9:32 AM',
        isMe: true,
      );

      ChatData.instance.addDirectMessage(
        conversationId: conversationId,
        text: 'I am good too. Welcome to WAYV!',
        time: '9:35 AM',
        isMe: false,
      );
    }

    ChatData.instance.markDirectConversationRead(
      conversationId,
    );
  }

  void sendMessage() {
    final text = messageController.text.trim();

    if (text.isEmpty) return;

    if (editingMessageId != null) {
      final success = ChatData.instance.editDirectMessage(
        conversationId: conversationId,
        messageId: editingMessageId!,
        newText: text,
      );

      if (success) {
        messageController.clear();
        editingMessageId = null;
        setState(() {});
      }

      return;
    }

    ChatData.instance.addDirectMessage(
      conversationId: conversationId,
      text: text,
      time: TimeOfDay.now().format(context),
      isMe: true,
      replyToId: replyingToId,
      replyToText: replyingToText,
    );

    messageController.clear();
    replyingToId = null;
    replyingToText = null;

    setState(() {});

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  static const String _photoLabel = '📷 Photo';

  Future<void> sendImage(ImageSource source) async {
    final image = await ImagePicker().pickImage(
      source: source,
      imageQuality: 75,
      maxWidth: 1080,
    );

    if (image == null || !mounted) return;

    final caption = messageController.text.trim();

    ChatData.instance.addDirectMessage(
      conversationId: conversationId,
      text: caption.isEmpty ? _photoLabel : caption,
      time: TimeOfDay.now().format(context),
      isMe: true,
      replyToId: replyingToId,
      replyToText: replyingToText,
      attachmentType: 'image',
      attachmentUrl: image.path,
    );

    messageController.clear();

    setState(() {
      replyingToId = null;
      replyingToText = null;
      editingMessageId = null;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void chooseImage() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined, color: Colors.black),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.pop(sheetContext);
                sendImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_camera_outlined,
                color: Colors.black,
              ),
              title: const Text('Camera'),
              onTap: () {
                Navigator.pop(sheetContext);
                sendImage(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  void openImage(String path) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: Center(
            child: InteractiveViewer(child: Image.file(File(path))),
          ),
        ),
      ),
    );
  }

  void startReply(Map<String, dynamic> message) {
    setState(() {
      replyingToId = message['id']?.toString();
      replyingToText =
          message['isDeleted'] == true
              ? 'This message was deleted'
              : message['text']?.toString() ?? '';
      editingMessageId = null;
      messageController.clear();
    });
  }

  void startEdit(Map<String, dynamic> message) {
    if (message['isMe'] != true ||
        message['isDeleted'] == true) {
      return;
    }

    setState(() {
      editingMessageId = message['id']?.toString();
      replyingToId = null;
      replyingToText = null;
      messageController.text = message['text']?.toString() ?? '';
    });
  }

  Future<void> deleteMessage(
    Map<String, dynamic> message,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Delete message?'),
        content: const Text(
          'This message will be replaced with a deletion notice.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.black54),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final success = ChatData.instance.deleteDirectMessage(
      conversationId: conversationId,
      messageId: message['id'].toString(),
    );

    if (success) {
      setState(() {
        if (editingMessageId == message['id']) {
          editingMessageId = null;
          messageController.clear();
        }

        if (replyingToId == message['id']) {
          replyingToId = null;
          replyingToText = null;
        }
      });
    }
  }

  void showMessageActions(Map<String, dynamic> message) {
    final isMe = message['isMe'] == true;
    final isDeleted = message['isDeleted'] == true;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply, color: Colors.black),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(sheetContext);
                startReply(message);
              },
            ),
            if (isMe && !isDeleted)
              ListTile(
                leading: const Icon(Icons.edit, color: Colors.black),
                title: const Text('Edit message'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  startEdit(message);
                },
              ),
            if (isMe && !isDeleted)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Delete message',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  deleteMessage(message);
                },
              ),
          ],
        ),
      ),
    );
  }

  DateTime _messageDate(Map<String, dynamic> message) {
    final value = message['createdAt'];

    if (value is DateTime) return value;

    return DateTime.now();
  }

  String _formatMessageTime(DateTime date) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
    );
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();

    if (DateUtils.isSameDay(date, now)) return 'Today';

    final yesterday = now.subtract(const Duration(days: 1));

    if (DateUtils.isSameDay(date, yesterday)) {
      return 'Yesterday';
    }

    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  bool _shouldShowDate(
    List<Map<String, dynamic>> items,
    int index,
  ) {
    if (index == 0) return true;

    return !DateUtils.isSameDay(
      _messageDate(items[index]),
      _messageDate(items[index - 1]),
    );
  }

  Widget _messageStatus(String status) {
    switch (status) {
      case 'delivered':
        return const Icon(
          Icons.done_all,
          size: 14,
          color: Colors.white60,
        );
      case 'read':
        return const Icon(
          Icons.done_all,
          size: 14,
          color: Colors.white,
        );
      default:
        return const Icon(
          Icons.done,
          size: 14,
          color: Colors.white60,
        );
    }
  }

  Widget _messageBubble(Map<String, dynamic> message) {
    final text = message['text']?.toString() ?? '';
    final isMe = message['isMe'] == true;
    final isDeleted = message['isDeleted'] == true;
    final date = _messageDate(message);

    final replyText = message['replyToText']?.toString();
    final status = message['status']?.toString() ?? 'sent';

    return GestureDetector(
      onLongPress: () => showMessageActions(message),
      child: Align(
        alignment: isMe
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            color: isMe
                ? Colors.black
                : const Color(0xFFF1F1F1),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isMe ? 18 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (replyText != null && replyText.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.13)
                        : Colors.black.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                    border: Border(
                      left: BorderSide(
                        color: isMe ? Colors.white70 : Colors.black54,
                        width: 3,
                      ),
                    ),
                  ),
                  child: Text(
                    replyText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isMe ? Colors.white70 : Colors.black54,
                      fontSize: 11,
                    ),
                  ),
                ),
              if (message['attachmentType'] == 'image' &&
                  message['attachmentUrl'] != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () =>
                        openImage(message['attachmentUrl'] as String),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(message['attachmentUrl'] as String),
                        width: 220,
                        height: 240,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.grey,
                          size: 50,
                        ),
                      ),
                    ),
                  ),
                ),
              if (!(message['attachmentType'] == 'image' && text == _photoLabel))
              Text(
                text,
                style: TextStyle(
                  color: isMe ? Colors.white : Colors.black,
                  fontSize: 14,
                  height: 1.4,
                  fontStyle: isDeleted ? FontStyle.italic : FontStyle.normal,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message['isEdited'] == true && !isDeleted)
                    const Padding(
                      padding: EdgeInsets.only(right: 5),
                      child: Text(
                        'Edited',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  Text(
                    _formatMessageTime(date),
                    style: TextStyle(
                      color: isMe ? Colors.white60 : Colors.black45,
                      fontSize: 9,
                    ),
                  ),
                  if (isMe && !isDeleted) ...[
                    const SizedBox(width: 4),
                    _messageStatus(status),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _composerNotice() {
    final isEditing = editingMessageId != null;

    if (!isEditing && replyingToId == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F0F0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEditing ? 'Editing message' : 'Replying to message',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (!isEditing)
                  Text(
                    replyingToText ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              setState(() {
                replyingToId = null;
                replyingToText = null;
                editingMessageId = null;
                messageController.clear();
              });
            },
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final conversationMessages = messages;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: MediaQuery.of(context).orientation == Orientation.landscape &&
              MediaQuery.of(context).viewInsets.bottom > 0
          ? null
          : AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.black,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: const Color(0xFFEEEEEE),
              child: Text(
                widget.avatar,
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.name,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    widget.username,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.call_outlined, color: Colors.black),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.more_vert, color: Colors.black),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
        children: [
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 20,
              ),
              itemCount: conversationMessages.length,
              itemBuilder: (context, index) {
                final message = conversationMessages[index];
                final date = _messageDate(message);

                return Column(
                  children: [
                    if (_shouldShowDate(conversationMessages, index))
                      Padding(
                        padding: const EdgeInsets.only(
                          top: 8,
                          bottom: 18,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F1F1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _formatDateLabel(date),
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    _messageBubble(message),
                  ],
                );
              },
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
              14,
              12,
              14,
              12,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFEEEEEE)),
              ),
            ),
            child: Column(
              children: [
                _composerNotice(),
                Row(
                  children: [
                    IconButton(
                      onPressed: chooseImage,
                      icon: const Icon(
                        Icons.add_circle_outline,
                        color: Colors.black,
                        size: 25,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: messageController,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) => sendMessage(),
                        decoration: InputDecoration(
                          hintText: editingMessageId != null
                              ? 'Edit your message...'
                              : 'Write a message...',
                          hintStyle: const TextStyle(
                            color: Colors.grey,
                            fontSize: 13,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF5F5F5),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(25),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: sendMessage,
                      child: Container(
                        width: 45,
                        height: 45,
                        decoration: const BoxDecoration(
                          color: Colors.black,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          editingMessageId != null
                              ? Icons.check
                              : Icons.send_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}