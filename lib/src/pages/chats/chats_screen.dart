
import 'package:flutter/material.dart';
import 'chat_conversation_screen.dart';
import 'new_chat_screen.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final TextEditingController searchController =
      TextEditingController();

  final List<Map<String, dynamic>> conversations = [
    {
      'name': 'Alex Morgan',
      'username': '@alexmorgan',
      'message': 'Hey! How are you doing?',
      'time': '9:42 AM',
      'unread': 2,
      'online': true,
      'avatar': 'A',
    },
    {
      'name': 'Sophia James',
      'username': '@sophiaj',
      'message': 'That sounds amazing!',
      'time': '8:30 AM',
      'unread': 0,
      'online': true,
      'avatar': 'S',
    },
    {
      'name': 'Daniel Lee',
      'username': '@daniellee',
      'message': 'Send me the pictures.',
      'time': 'Yesterday',
      'unread': 0,
      'online': false,
      'avatar': 'D',
    },
    {
      'name': 'Mia Anderson',
      'username': '@miaanderson',
      'message': 'Thank you so much ❤️',
      'time': 'Yesterday',
      'unread': 1,
      'online': false,
      'avatar': 'M',
    },
    {
      'name': 'Noah Williams',
      'username': '@noahw',
      'message': 'See you soon!',
      'time': 'Monday',
      'unread': 0,
      'online': false,
      'avatar': 'N',
    },
  ];

  List<Map<String, dynamic>> get filteredConversations {
    final query = searchController.text.toLowerCase().trim();

    if (query.isEmpty) return conversations;

    return conversations.where((chat) {
      return chat['name'].toString().toLowerCase().contains(query) ||
          chat['username'].toString().toLowerCase().contains(query);
    }).toList();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void openConversation(Map<String, dynamic> chat) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatConversationScreen(
          name: chat['name'],
          username: chat['username'],
          avatar: chat['avatar'],
        ),
      ),
    );
  }

  void openNewChat() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const NewChatScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chats = filteredConversations;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // HEADER
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Row(
                children: [
                  const Text(
                    'Chats',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                      letterSpacing: -1,
                    ),
                  ),
                  const Spacer(),
                  _headerButton(
                    icon: Icons.edit_square,
                    onTap: () {},
                  ),
                  const SizedBox(width: 10),
                  _headerButton(
                    icon: Icons.add,
                    onTap: openNewChat,
                  ),
                ],
              ),
            ),

            // SEARCH BAR
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search conversations',
                  hintStyle: const TextStyle(
                    color: Colors.grey,
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Colors.black54,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF5F5F5),
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 15),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // MESSAGES HEADING
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Text(
                    'Messages',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${chats.length} conversations',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // CONVERSATION LIST
            Expanded(
              child: chats.isEmpty
                  ? const Center(
                      child: Text(
                        'No conversations found',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      itemCount: chats.length,
                      separatorBuilder: (context, index) =>
                          const Divider(
                        height: 1,
                        indent: 72,
                        color: Color(0xFFF0F0F0),
                      ),
                      itemBuilder: (context, index) {
                        final chat = chats[index];
                        return _conversationTile(chat);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 43,
        height: 43,
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          color: Colors.black,
          size: 21,
        ),
      ),
    );
  }

  Widget _conversationTile(Map<String, dynamic> chat) {
    final unread = chat['unread'] as int;
    final online = chat['online'] as bool;

    return InkWell(
      onTap: () => openConversation(chat),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(
          children: [
            // PROFILE AVATAR
            Stack(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: const Color(0xFFEEEEEE),
                  child: Text(
                    chat['avatar'],
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                    ),
                  ),
                ),
                if (online)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(width: 13),

            // CHAT DETAILS
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat['name'],
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    chat['message'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: unread > 0
                          ? Colors.black
                          : Colors.grey.shade600,
                      fontWeight: unread > 0
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // TIME AND UNREAD COUNT
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  chat['time'],
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                if (unread > 0)
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$unread',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
