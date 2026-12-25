
import 'package:flutter/material.dart';
import 'chat_conversation_screen.dart';

class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  final TextEditingController searchController =
      TextEditingController();

  final List<Map<String, dynamic>> suggestedUsers = [
    {
      'name': 'Olivia Smith',
      'username': '@oliviasmith',
      'avatar': 'O',
      'online': true,
    },
    {
      'name': 'Ethan Brown',
      'username': '@ethanbrown',
      'avatar': 'E',
      'online': true,
    },
    {
      'name': 'Ava Johnson',
      'username': '@avajohnson',
      'avatar': 'A',
      'online': false,
    },
    {
      'name': 'Lucas Martin',
      'username': '@lucasmartin',
      'avatar': 'L',
      'online': true,
    },
    {
      'name': 'Isabella Wilson',
      'username': '@isabellaw',
      'avatar': 'I',
      'online': false,
    },
    {
      'name': 'Noah Williams',
      'username': '@noahw',
      'avatar': 'N',
      'online': false,
    },
  ];

  List<Map<String, dynamic>> get filteredUsers {
    final query = searchController.text.toLowerCase().trim();

    if (query.isEmpty) return suggestedUsers;

    return suggestedUsers.where((user) {
      return user['name'].toString().toLowerCase().contains(query) ||
          user['username'].toString().toLowerCase().contains(query);
    }).toList();
  }

  void openConversation(Map<String, dynamic> user) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatConversationScreen(
          name: user['name'],
          username: user['username'],
          avatar: user['avatar'],
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final users = filteredUsers;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.black,
            size: 19,
          ),
        ),
        title: const Text(
          'New Chat',
          style: TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Column(
        children: [
          // SEARCH
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: TextField(
              controller: searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search people...',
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

          // SECTION TITLE
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Suggested people',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.black,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // USERS
          Expanded(
            child: users.isEmpty
                ? const Center(
                    child: Text(
                      'No people found',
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
                    itemCount: users.length,
                    separatorBuilder: (context, index) =>
                        const Divider(
                      height: 1,
                      indent: 65,
                      color: Color(0xFFF0F0F0),
                    ),
                    itemBuilder: (context, index) {
                      final user = users[index];

                      return _userTile(user);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _userTile(Map<String, dynamic> user) {
    final online = user['online'] as bool;

    return InkWell(
      onTap: () => openConversation(user),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xFFEEEEEE),
                  child: Text(
                    user['avatar'],
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (online)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 12,
                      height: 12,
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

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user['name'],
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    user['username'],
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            const Icon(
              Icons.chevron_right,
              color: Colors.grey,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
