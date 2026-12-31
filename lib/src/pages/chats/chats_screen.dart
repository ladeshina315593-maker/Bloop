import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'chat_extras.dart';
import 'real_chat.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final TextEditingController searchController =
      TextEditingController();

  final People _people = People();
  final PresenceKeeper _presence = PresenceKeeper();
  List<Map<String, dynamic>> _chats = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _chatSub;
  Timer? _clock;
  String? _error;

  // Active filter: All, Unread, Unreplied, Groups
  String _filter = 'All';

  void _listen() {
    _chatSub = ChatService.myChats().listen(
      (snapshot) {
        final me = ChatService.me;
        final chats = <Map<String, dynamic>>[];

        for (final doc in snapshot.docs) {
          final data = doc.data();
          final isGroup = data['isGroup'] == true;
          final updated =
              (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
          final hidden = (data['hidden'] as Map<String, dynamic>?)?[me];
          final cleared = (data['cleared'] as Map<String, dynamic>?)?[me];

          if (data['lastMessage'] == null) continue;
          if (hidden is Timestamp && !updated.isAfter(hidden.toDate())) {
            continue;
          }

          final members = List<String>.from(data['members'] as List);
          final unread = data['unread'] as Map<String, dynamic>?;
          final empty =
              cleared is Timestamp && !updated.isAfter(cleared.toDate());

          chats.add({
            'id': doc.id,
            'isGroup': isGroup,
            'uid': isGroup
                ? null
                : members.firstWhere((uid) => uid != me, orElse: () => me),
            'groupName': data['name'],
            'groupPhoto': data['photoUrl'],
            'message': empty ? '' : data['lastMessage'] ?? '',
            'lastSenderId': data['lastSenderId'],
            'unread': (unread?[me] as num?)?.toInt() ?? 0,
            '_lastUpdated': updated,
          });
        }

        chats.sort((a, b) => (b['_lastUpdated'] as DateTime)
            .compareTo(a['_lastUpdated'] as DateTime));

        if (mounted) {
          setState(() {
            _chats = chats;
            _error = null;
          });
        }
      },
      onError: (e) {
        if (mounted) setState(() => _error = 'Could not load chats');
      },
    );
  }

  String _timeLabel(DateTime date) {
    if (DateUtils.isSameDay(date, DateTime.now())) {
      return TimeOfDay.fromDateTime(date).format(context);
    }
    return '${date.day}/${date.month}';
  }

  List<Map<String, dynamic>> get allConversations {
    return [
      for (final original in _chats) _withDetails(original),
    ];
  }

  Map<String, dynamic> _withDetails(Map<String, dynamic> original) {
    final chat = Map<String, dynamic>.from(original);
    final uid = chat['uid'] as String?;

    if (uid == null) {
      chat['name'] = chat['groupName'] ?? 'Group';
      chat['username'] = '';
      chat['photo'] = chat['groupPhoto'];
      chat['online'] = false;
    } else {
      final person = _people.of(uid);
      chat['name'] = person?.fullName ?? 'WAYV user';
      chat['username'] = '@${person?.username ?? ''}';
      chat['photo'] = person?.profilePictureUrl;
      chat['online'] = _people.isOnline(uid);
    }
    chat['time'] = _timeLabel(chat['_lastUpdated'] as DateTime);
    chat['unreplied'] = chat['lastSenderId'] != null &&
        chat['lastSenderId'] != ChatService.me;
    return chat;
  }

  List<Map<String, dynamic>> get filteredConversations {
    final query = searchController.text.toLowerCase().trim();

    return allConversations.where((chat) {
      // 1. Filter logic
      if (_filter == 'Unread') {
        final unread = (chat['unread'] as int?) ?? 0;
        if (unread <= 0) return false;
      } else if (_filter == 'Unreplied') {
        if (chat['unreplied'] != true) return false;
      } else if (_filter == 'Groups') {
        if (chat['isGroup'] != true) return false;
      }

      // 2. Search logic
      if (query.isEmpty) return true;

      final name = chat['name'].toString().toLowerCase();
      final username =
          (chat['username'] ?? '').toString().toLowerCase();

      return name.contains(query) || username.contains(query);
    }).toList();
  }

  void _go(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void openConversation(Map<String, dynamic> chat) {
    _go(chat['isGroup'] == true
        ? RealChatScreen(groupId: chat['id'] as String)
        : RealChatScreen(otherUid: chat['uid'] as String));
  }

  void openNewChat() => _go(const PeoplePicker());

  void openCreateGroup() => _go(const NewGroupScreen());

  // Hold a chat to clear or delete it
  void _chatOptions(Map<String, dynamic> chat) {
    final id = chat['id'] as String;

    Future<void> run(String title, String yes, Future<void> Function() action)
        async {
      if (await ChatService.confirm(context, title, yes)) await action();
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: const Text('Clear chat'),
              onTap: () {
                Navigator.pop(sheet);
                run('Clear this chat for you?', 'Clear',
                    () => ChatService.clear(id));
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text(
                'Delete chat',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(sheet);
                run('Delete this chat for you?', 'Delete',
                    () => ChatService.hide(id));
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _people.addListener(refreshChats);
    _presence.start();
    _listen();
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshChats(),
    );
  }

  void refreshChats() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _presence.stop();
    _chatSub?.cancel();
    _clock?.cancel();
    _people.dispose();
    searchController.dispose();
    super.dispose();
  }

  Widget _filterChip(String label) {
    final selected = _filter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: GestureDetector(
        onTap: () => setState(() => _filter = label),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? Colors.black : const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? Colors.black : const Color(0xFFDADADA),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.black,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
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
                    icon: Icons.groups_outlined,
                    onTap: openCreateGroup,
                  ),
                  const SizedBox(width: 10),
                  _headerButton(
                    icon: Icons.add,
                    onTap: openNewChat,
                  ),
                ],
              ),
            ),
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
                  suffixIcon: searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(searchController.clear),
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
            const SizedBox(height: 14),
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _filterChip('All'),
                  _filterChip('Unread'),
                  _filterChip('Unreplied'),
                  _filterChip('Groups'),
                ],
              ),
            ),
            const SizedBox(height: 18),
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
            Expanded(
              child: chats.isEmpty
                  ? Center(
                      child: Text(
                        _error ?? 'No chats yet. Tap + to find someone.',
                        style: const TextStyle(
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
                        return _conversationTile(chats[index]);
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
    final unread = (chat['unread'] as int?) ?? 0;
    final online = chat['online'] == true;
    final isGroup = chat['isGroup'] == true;

    return InkWell(
      onTap: () => openConversation(chat),
      onLongPress: () => _chatOptions(chat),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: const Color(0xFFEEEEEE),
                  backgroundImage: chat['photo'] == null ||
                          (chat['photo'] as String).isEmpty
                      ? null
                      : NetworkImage(chat['photo'] as String),
                  child: chat['photo'] == null ||
                          (chat['photo'] as String).isEmpty
                      ? Icon(
                          isGroup ? Icons.groups : Icons.person,
                          color: Colors.black54,
                        )
                      : null,
                ),
                if (online && !isGroup)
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat['name'].toString(),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    chat['message'].toString(),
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  chat['time'].toString(),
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
                      color: Colors.red,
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