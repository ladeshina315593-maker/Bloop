import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

// The chat on screen now, so it does not alert me about itself
String? openChatId;

// Asks the WAYV server to send a phone notification.
// It never stops the like, comment, follow or post if it fails.
Future<void> sendAlert(
  String type, {
  String? postId,
  String? commentId,
  String? targetUid,
  String? chatId,
  String? messageId,
}) async {
  try {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return;

    await Supabase.instance.client.functions.invoke(
      'notify',
      headers: {'x-firebase-token': token},
      body: {
        'type': type,
        'postId': postId,
        'commentId': commentId,
        'targetUid': targetUid,
        'chatId': chatId,
        'messageId': messageId,
      },
    );
  } catch (e) {
    debugPrint('WAYV: alert not sent: $e');
  }
}
