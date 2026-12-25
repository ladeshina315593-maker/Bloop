
import 'package:flutter/material.dart';

import 'chat_conversation_screen.dart';
import 'new_chat_screen.dart';
import 'create_group_screen.dart';
import 'group_chat_screen.dart';
import 'chat_data.dart';

class ChatRoutes {
  static Future<void> openConversation(
    BuildContext context, {
    required String name,
    required String username,
    required String avatar,
  }) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatConversationScreen(
          name: name,
          username: username,
          avatar: avatar,
        ),
      ),
    );
  }

  static Future<void> openNewChat(BuildContext context) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NewChatScreen(),
      ),
    );
  }

  static Future<void> openCreateGroup(BuildContext context) async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => const CreateGroupScreen(),
      ),
    );

    if (result == null || !context.mounted) return;

    final groupName = result['name'] as String;
    final members = List<String>.from(result['members'] as List);

    final groupId = ChatData.instance.addGroup(
      name: groupName,
      members: members,
    );

    if (!context.mounted) return;

    await openGroupConversation(
      context,
      groupId: groupId,
      groupName: groupName,
      members: members,
    );
  }

  static Future<void> openGroupConversation(
    BuildContext context, {
    required String groupId,
    required String groupName,
    required List<String> members,
  }) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GroupChatScreen(
          groupId: groupId,
          groupName: groupName,
          members: members,
        ),
      ),
    );
  }
}
