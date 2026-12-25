
import 'package:flutter/foundation.dart';

class ChatData extends ChangeNotifier {
  ChatData._();

  static final ChatData instance = ChatData._();

  final List<Map<String, dynamic>> groups = [];

  void addGroup({
    required String name,
    required List<String> members,
  }) {
    final group = {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': name,
      'members': List<String>.from(members),
      'message': 'Group created',
      'time': 'Now',
      'unread': 0,
      'avatar': 'G',
      'isGroup': true,
    };

    groups.insert(0, group);
    notifyListeners();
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
}
