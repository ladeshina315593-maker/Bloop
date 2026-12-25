
import 'package:flutter/material.dart';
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

    ChatData.instance.addDirectMessage(
      conversationId: conversationId,
      text: text,
      time: TimeOfDay.now().format(context),
      isMe: true,
    );

    messageController.clear();

    setState(() {});

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  DateTime _messageDate(Map<String, dynamic> message) {
    final value = message['createdAt'];

    if (value is DateTime) {
      return value;
    }

    return DateTime.now();
  }

  String _formatMessageTime(DateTime date) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
    );
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();

    if (DateUtils.isSameDay(date, now)) {
      return 'Today';
    }

    final yesterday = now.subtract(const Duration(days: 1));

    if (DateUtils.isSameDay(date, yesterday)) {
      return 'Yesterday';
    }

    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  bool _shouldShowDate(
    List<Map<String, dynamic>> messages,
    int index,
  ) {
    if (index == 0) return true;

    final currentDate = _messageDate(messages[index]);
    final previousDate = _messageDate(messages[index - 1]);

    return !DateUtils.isSameDay(currentDate, previousDate);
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

      case 'sent':
      default:
        return const Icon(
          Icons.done,
          size: 14,
          color: Colors.white60,
        );
    }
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
      appBar: AppBar(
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
            icon: const Icon(
              Icons.call_outlined,
              color: Colors.black,
            ),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.more_vert,
              color: Colors.black,
            ),
          ),
        ],
      ),
      body: Column(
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
                    if (_shouldShowDate(
                      conversationMessages,
                      index,
                    ))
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
                    _messageBubble(
                      text: message['text'].toString(),
                      isMe: message['isMe'] as bool,
                      time: _formatMessageTime(date),
                      status: message['status']?.toString() ?? 'sent',
                    ),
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
              MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(
                  color: Color(0xFFEEEEEE),
                ),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () {},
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
                    textCapitalization:
                        TextCapitalization.sentences,
                    onSubmitted: (_) => sendMessage(),
                    decoration: InputDecoration(
                      hintText: 'Write a message...',
                      hintStyle: const TextStyle(
                        color: Colors.grey,
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF5F5F5),
                      contentPadding:
                          const EdgeInsets.symmetric(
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
                    child: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageBubble({
    required String text,
    required bool isMe,
    required String time,
    required String status,
  }) {
    return Align(
      alignment:
          isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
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
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              text,
              style: TextStyle(
                color: isMe ? Colors.white : Colors.black,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: TextStyle(
                    color: isMe
                        ? Colors.white60
                        : Colors.black45,
                    fontSize: 9,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  _messageStatus(status),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
