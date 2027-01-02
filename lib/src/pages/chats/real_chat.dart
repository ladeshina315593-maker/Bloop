import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, FileOptions;

import '../home/home_screen.dart' show WayvPostCard;
import '../../services/notify.dart';
import '../games/arcade_games.dart';
import '../games/board_games.dart';
import '../games/chess_screen.dart';
import '../games/how_to_play.dart';
import '../games/pool_screen.dart';
import '../games/target_games.dart';
import '../games/turn_games.dart';
import '../posts/posts.dart' show Post;
import '../profile/user_profile_screen.dart';
import 'chat_extras.dart';

typedef MessageDoc = QueryDocumentSnapshot<Map<String, dynamic>>;

// ---------------- BUILT-IN EMOJI LIST ----------------

const List<String> kAllEmojis = [
  // Hearts & Love
  '❤️', '🩷', '🧡', '💛', '💚', '💙', '🩵', '💜', '🤎', '🖤', '🩶', '🤍',
  '💔', '❤️‍🔥', '❤️‍🩹', '❣️', '💕', '💞', '💓', '💗', '💖', '💘', '💝', '💟',
  '♥️', '💌', '💋', '🥰', '😍', '🤩', '😘', '😗', '😙', '😚',

  // Smileys & Faces
  '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂', '🙂', '🙃', '🫠', '😉',
  '😊', '😇', '🥹', '😋', '😛', '😝', '😜', '🤪', '🤨', '🧐', '🤓', '😎',
  '🥸', '🤩', '🥳', '😏', '😒', '😞', '😔', '😟', '😕', '🫤', '😣', '😖',
  '😫', '😩', '🥺', '😢', '😭', '😤', '😠', '😡', '🤬', '🤯', '😳', '🥵',
  '🥶', '😱', '😨', '😰', '😥', '😓', '🫣', '🤗', '🫡', '🤔', '🫢', '🤭',
  '🤫', '🤥', '😶', '😐', '😑', '😬', '🙄', '😯', '😦', '😧', '😮', '😲',
  '🥱', '😴', '🤤', '😪', '😵', '😵‍💫', '🤐', '🥴', '🤢', '🤮', '🤧', '😷',
  '🤒', '🤕', '🤑', '🤠', '😈', '👿', '👹', '👺', '🤡', '💩', '👻', '💀',
  '☠️', '👽', '👾', '🤖', '🎃', '😺', '😸', '😹', '😻', '😼', '😽', '🙀',
  '😿', '😾',

  // Gestures & People
  '👍', '👎', '👌', '🤌', '🤏', '✌️', '🤞', '🫰', '🤟', '🤘', '🤙', '👈',
  '👉', '👆', '🖕', '👇', '☝️', '🫵', '👋', '🤚', '🖐️', '✋', '🖖', '🫱',
  '🫲', '🫳', '🫴', '👏', '🙌', '🫶', '👐', '🤲', '🤝', '🙏', '✍️', '💅',
  '🤳', '💪', '🦾', '🦿', '🦵', '🦶', '👂', '🦻', '👃', '🧠', '🫀', '🫁',
  '🦷', '🦴', '👀', '👁️', '👅', '👄', '🫦', '👶', '🧒', '👦', '👧', '🧑',
  '👱', '👨', '🧔', '👩', '🧓', '👴', '👵', '🙍', '🙎', '🙅', '🙆', '💁',
  '🙋', '🧏', '🙇', '🤦', '🤷', '👮', '🕵️', '💂', '🥷', '👷', '🫅', '🤴',
  '👸', '👳', '👲', '🧕', '🤵', '👰', '🤰', '🫃', '🫄', '🤱', '👼', '🎅',
  '🤶', '🦸', '🦹', '🧙', '🧚', '🧛', '🧜', '🧝', '🧞', '🧟', '🧌', '💆',
  '💇', '🚶', '🧍', '🧎', '🏃', '💃', '🕺', '🕴️', '👯', '🧖', '🧗', '🤺',
  '🏇', '⛷️', '🏂', '🏌️', '🏄', '🚣', '🏊', '⛹️', '🏋️', '🚴', '🚵', '🤸',
  '🤼', '🤽', '🤾', '🤹', '🧘', '🛀', '🛌', '👭', '👫', '👬', '💏', '💑',
  '👪',

  // Animals & Nature
  '🐶', '🐱', '🐭', '🐹', '🐰', '🦊', '🐻', '🐼', '🐻‍❄️', '🐨', '🐯', '🦁',
  '🐮', '🐷', '🐽', '🐸', '🐵', '🙈', '🙉', '🙊', '🐒', '🐔', '🐧', '🐦',
  '🐤', '🐣', '🐥', '🦆', '🦅', '🦉', '🦇', '🐺', '🐗', '🐴', '🦄', '🐝',
  '🪱', '🐛', '🦋', '🐌', '🐞', '🐜', '🪰', '🪲', '🪳', '🦟', '🦗', '🕷️',
  '🕸️', '🦂', '🐢', '🐍', '🦎', '🦖', '🦕', '🐙', '🦑', '🦐', '🦞', '🦀',
  '🐡', '🐠', '🐟', '🐬', '🐳', '🐋', '🦈', '🐊', '🐅', '🐆', '🦓', '🦍',
  '🦧', '🐘', '🦛', '🦏', '🐪', '🐫', '🦒', '🦘', '🦬', '🐃', '🐂', '🐄',
  '🐎', '🐖', '🐏', '🐑', '🦙', '🐐', '🦌', '🐕', '🐩', '🦮', '🐕‍🦺', '🐈',
  '🐈‍⬛', '🪶', '🐓', '🦃', '🦤', '🦚', '🦜', '🦢', '🦩', '🕊️', '🐇', '🦝',
  '🦨', '🦡', '🦫', '🦦', '🦥', '🐁', '🐀', '🐿️', '🦔', '🐾', '🐉', '🐲',
  '🌵', '🎄', '🌲', '🌳', '🌴', '🪵', '🌱', '🌿', '☘️', '🍀', '🎍', '🎋',
  '🍃', '🍂', '🍁', '🍄', '🐚', '🪨', '🌾', '💐', '🌷', '🌹', '🥀', '🌺',
  '🌸', '🌼', '🌻', '🌞', '🌝', '🌛', '🌜', '🌚', '🌕', '🌖', '🌗', '🌘',
  '🌑', '🌒', '🌓', '🌔', '🌙', '🌎', '🌍', '🌏', '🪐', '💫', '⭐', '🌟',
  '✨', '⚡', '☄️', '💥', '🔥', '🌪️', '🌈', '☀️', '🌤️', '⛅', '🌥️', '☁️',
  '🌦️', '🌧️', '⛈️', '🌩️', '🌨️', '❄️', '☃️', '⛄', '🌬️', '💨', '💧', '💦',
  '🫧', '☔', '☂️', '🌊', '🌫️',

  // Food & Drink
  '🍏', '🍎', '🍐', '🍊', '🍋', '🍌', '🍉', '🍇', '🍓', '🫐', '🍈', '🍒',
  '🍑', '🥭', '🍍', '🥥', '🥝', '🍅', '🍆', '🥑', '🥦', '🥬', '🥒', '🌶️',
  '🫑', '🌽', '🥕', '🫒', '🧄', '🧅', '🥔', '🍠', '🫘', '🥐', '🥯', '🍞',
  '🥖', '🥨', '🧀', '🥚', '🍳', '🧈', '🥞', '🧇', '🥓', '🥩', '🍗', '🍖',
  '🌭', '🍔', '🍟', '🍕', '🫓', '🥪', '🥙', '🧆', '🌮', '🌯', '🫔', '🥗',
  '🥘', '🫕', '🍝', '🍜', '🍲', '🍛', '🍣', '🍱', '🥟', '🦪', '🍤', '🍙',
  '🍚', '🍘', '🍥', '🥠', '🥮', '🍢', '🍡', '🍧', '🍨', '🍦', '🥧', '🧁',
  '🍰', '🎂', '🍮', '🍭', '🍬', '🍫', '🍿', '🍩', '🍪', '🌰', '🥜', '🍯',
  '🥛', '🍼', '🫖', '☕', '🍵', '🧃', '🥤', '🧋', '🍶', '🍺', '🍻', '🥂',
  '🍷', '🥃', '🍸', '🍹', '🧉', '🍾', '🧊', '🥄', '🍴', '🍽️', '🥣', '🥡',
  '🥢', '🧂',

  // Activities & Sports
  '⚽', '🏀', '🏈', '⚾', '🥎', '🎾', '🏐', '🏉', '🥏', '🎱', '🪀', '🏓',
  '🏸', '🏒', '🏑', '🥍', '🏏', '🪃', '🥅', '⛳', '🪁', '🏹', '🎣', '🤿',
  '🥊', '🥋', '🎽', '🛹', '🛼', '🛷', '⛸️', '🥌', '🎿', '⛸️', '🎯', '🪀',
  '🪃', '🎮', '🕹️', '🎰', '🎲', '🧩', '🧸', '🪅', '🪩', '🪆', '♟️', '🎭',
  '🎨', '🧵', '🪡', '🧶', '🪢', '🎼', '🎵', '🎶', '🎤', '🎧', '🎷', '🪗',
  '🎸', '🎹', '🎺', '🎻', '🪕', '🥁', '🪘', '🎬', '🏆', '🏅', '🥇', '🥈',
  '🥉', '🎖️', '🎗️', '🎟️', '🎫', '🎪', '🤹', '🎉', '🎊', '🎈', '🎂', '🎁',
  '🎀', '🪄', '🎃', '🎄', '🎆', '🎇', '🧨', '✨', '🎐', '🎏', '🎑', '🧧',

  // Travel & Places
  '🚗', '🚕', '🚙', '🚌', '🚎', '🏎️', '🚓', '🚑', '🚒', '🚐', '🛻', '🚚',
  '🚛', '🚜', '🦯', '🦽', '🦼', '🛴', '🚲', '🛵', '🏍️', '🛺', '🚨', '🚔',
  '🚍', '🚘', '🚖', '🚡', '🚠', '🚟', '🚃', '🚋', '🚞', '🚝', '🚄', '🚅',
  '🚈', '🚂', '🚆', '🚇', '🚊', '🚉', '✈️', '🛫', '🛬', '🛩️', '💺', '🛰️',
  '🚀', '🛸', '🚁', '🛶', '⛵', '🚤', '🛥️', '🛳️', '⛴️', '🚢', '⚓', '🪝',
  '⛽', '🚧', '🚦', '🚥', '🚏', '🗺️', '🗿', '🗽', '🗼', '🏰', '🏯', '🏟️',
  '🎡', '🎢', '🎠', '⛲', '⛱️', '🏖️', '🏝️', '🏜️', '🌋', '⛰️', '🏔️', '🗻',
  '🏕️', '⛺', '🛖', '🏠', '🏡', '🏘️', '🏚️', '🏗️', '🏭', '🏢', '🏬', '🏣',
  '🏤', '🏥', '🏦', '🏨', '🏪', '🏫', '🏩', '💒', '🏛️', '⛪', '🕌', '🕍',
  '🛕', '🕋', '⛩️', '🛤️', '🛣️', '🗾', '🎑', '🏞️', '🌅', '🌄', '🌠', '🎇',
  '🌆', '🌇', '🌃', '🌌', '🌉', '🌁',

  // Objects & Symbols
  '⌚', '📱', '📲', '💻', '⌨️', '🖥️', '🖨️', '🖱️', '🖲️', '🕹️', '🗜️', '💽',
  '💾', '💿', '📀', '📼', '📷', '📸', '📹', '🎥', '📽️', '🎞️', '📞', '☎️',
  '📟', '📠', '📺', '📻', '🎙️', '🎚️', '🎛️', '🧭', '⏱️', '⏲️', '⏰', '🕰️',
  '⌛', '⏳', '📡', '🔋', '🪫', '🔌', '💡', '🔦', '🕯️', '🪔', '🧯', '🛢️',
  '💸', '💵', '💴', '💶', '💷', '🪙', '💰', '💳', '💎', '⚖️', '🪜', '🧰',
  '🪛', '🔧', '🔨', '⚒️', '🛠️', '⛏️', '🪚', '🔩', '⚙️', '🪤', '🧱', '⛓️',
  '🧲', '🔫', '💣', '🧨', '🪓', '🔪', '🗡️', '⚔️', '🛡️', '🚬', '⚰️', '🪦',
  '⚱️', '🏺', '🔮', '📿', '🧿', '💈', '⚗️', '🔭', '🔬', '🕳️', '🩹', '🩺',
  '💊', '💉', '🩸', '🧬', '🦠', '🧫', '🧪', '🌡️', '🧹', '🪠', '🧺', '🧻',
  '🚽', '🚰', '🚿', '🛁', '🛀', '🧼', '🪥', '🪒', '🧽', '🪣', '🧴', '🛎️',
  '🔑', '🗝️', '🚪', '🪑', '🛋️', '🛏️', '🛌', '🧸', '🪆', '🖼️', '🪞', '🪟',
  '🛍️', '🛒', '🎁', '🎈', '🎏', '🎀', '🪄', '🪙', '🧧', '📩', '📨', '📧',
  '💌', '📥', '📤', '📦', '🏷️', '🪧', '📪', '📫', '📬', '📭', '📮', '📯',
  '📜', '📃', '📄', '📑', '🧾', '📊', '📈', '📉', '🗒️', '🗓️', '📆', '📅',
  '🗑️', '📇', '🗃️', '🗳️', '🗄️', '📋', '📁', '📂', '🗂️', '🗞️', '📰', '📓',
  '📔', '📒', '📕', '📗', '📘', '📙', '📚', '📖', '🔖', '🧷', '🔗', '📎',
  '🖇️', '📐', '📏', '🧮', '📌', '📍', '✂️', '🖊️', '🖋️', '✒️', '🖌️', '🖍️',
  '📝', '✏️', '🔍', '🔎', '🔏', '🔐', '🔒', '🔓',

  // Symbols & Flags
  '💯', '💢', '💥', '💫', '💦', '💨', '🕳️', '💬', '🗨️', '🗯️', '💭', '💤',
  '✅', '❌', '❎', '➕', '➖', '➗', '✖️', '🟰', '♾️', '‼️', '⁉️', '❓',
  '❔', '❕', '❗', '〰️', '💲', '💱', '©️', '®️', '™️', '🔴', '🟠', '🟡',
  '🟢', '🔵', '🟣', '⚫', '⚪', '🟤', '🔞', '📵', '🚫', '💯', '🔞', '⚠️',
  '🚸', '⛔', '🚳', '🚭', '🚯', '🚱', '🚷', '📵', '🔕', '🔇', '🔈', '🔉',
  '🔊', '📢', '📣', '📯', '🔔', '🔔', '🎵', '🎶', '💹', '📳', '📴', '♀️',
  '♂️', '⚕️', '♻️', '⚜️', '🔱', '📛', '🔰', '⭕', '✅', '☑️', '✔️', '❎',
  '🔘', '🔘', '🔲', '🔳', '▪️', '▫️', '◾', '◽', '◼️', '◻️', '🟥', '🟧',
  '🟨', '🟩', '🟦', '🟪', '⬛', '⬜', '🟫', '🔶', '🔷', '🔸', '🔹', '🔺',
  '🔻', '💠', '🔘', '🔘', '🏁', '🚩', '🎌', '🏴', '🏳️', '🏳️‍🌈', '🏴‍☠️',
];

// ---------------- DATA ----------------

class ChatService {
  static String get me => FirebaseAuth.instance.currentUser!.uid;

  static CollectionReference<Map<String, dynamic>> get chats =>
      FirebaseFirestore.instance.collection('chats');

  static String directId(String other) => ([me, other]..sort()).join('_');

  static Stream<QuerySnapshot<Map<String, dynamic>>> myChats() =>
      chats.where('members', arrayContains: me).snapshots();

  // Frequently used emojis (persisted in Firestore user doc)
  static List<String> frequentEmojis = [
    '❤️', '😂', '🤣', '😍', '🥰', '😮', '😢', '😭', '😡', '👍', '👎', '👏',
  ];

  static Future<void> loadFrequentEmojis() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(me)
          .get();
      final list = doc.data()?['frequentEmojis'] as List?;
      if (list != null && list.isNotEmpty) {
        frequentEmojis = list.map((e) => e.toString()).toList();
      }
    } catch (_) {}
  }

  static Future<void> rememberEmoji(String emoji) async {
    frequentEmojis.remove(emoji);
    frequentEmojis.insert(0, emoji);
    if (frequentEmojis.length > 21) {
      frequentEmojis = frequentEmojis.sublist(0, 21);
    }
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(me)
          .set({'frequentEmojis': frequentEmojis}, SetOptions(merge: true));
    } catch (_) {}
  }

  // Uploads a picture and gives back its link
  static Future<String> upload(File file, String name) async {
    final ext = file.path.split('.').last.toLowerCase();
    final type = ext == 'png' || ext == 'webp' ? ext : 'jpeg';
    final path = '$me/${name}_${DateTime.now().millisecondsSinceEpoch}.$type';
    final bucket = Supabase.instance.client.storage.from('avatars');
    await bucket.upload(
      path,
      file,
      fileOptions: FileOptions(contentType: 'image/$type'),
    );
    return bucket.getPublicUrl(path);
  }

  static Future<void> send(
    String chatId, {
    required List<String> members,
    required bool isGroup,
    String text = '',
    String imageUrl = '',
    bool sticker = false,
    bool bigEmoji = false,
    String? replyText,
    String? postId,
    String? gameId,
    bool system = false,
  }) async {
    final batch = FirebaseFirestore.instance.batch();
    final chat = chats.doc(chatId);

    final message = chat.collection('messages').doc();

    batch.set(message, {
      'senderId': me,
      'text': text,
      'imageUrl': imageUrl,
      'sticker': sticker,
      'bigEmoji': bigEmoji,
      'replyText': replyText,
      if (postId != null) 'postId': postId,
      if (gameId != null) 'gameId': gameId,
      if (system) 'system': true,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final preview = sticker
        ? 'Sticker'
        : text.isNotEmpty
            ? text
            : '📷 Photo';

    batch.set(
      chat,
      {
        if (!isGroup) 'members': members,
        'lastMessage': preview,
        'lastSenderId': me,
        'updatedAt': FieldValue.serverTimestamp(),
        'unread': {
          for (final uid in members)
            uid: uid == me ? 0 : FieldValue.increment(1),
        },
      },
      SetOptions(merge: true),
    );

    await batch.commit();
    if (!system) {
      sendAlert('message', chatId: chatId, messageId: message.id);
    }
  }

  // Small changes to a chat. A brand new chat has nothing to change yet.
  static Future<void> touch(String chatId, Map<String, dynamic> data) async {
    try {
      await chats.doc(chatId).update(data);
    } catch (_) {}
  }

  // Clear: empties the messages for me only
  static Future<void> clear(String chatId) => touch(chatId, {
        'cleared.$me': FieldValue.serverTimestamp(),
        'unread.$me': 0,
      });

  // Delete: also removes the chat from my list
  static Future<void> hide(String chatId) => touch(chatId, {
        'cleared.$me': FieldValue.serverTimestamp(),
        'hidden.$me': FieldValue.serverTimestamp(),
        'unread.$me': 0,
      });

  static Future<bool> confirm(
    BuildContext context,
    String title,
    String yes,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(yes, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    return result == true;
  }

  // ----- blocking -----

  static CollectionReference<Map<String, dynamic>> blockedOf(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('blocked');

  static Stream<QuerySnapshot<Map<String, dynamic>>> myBlocked() =>
      blockedOf(me).orderBy('blockedAt', descending: true).snapshots();

  static Future<bool> isBlockedByMe(String otherUid) async =>
      (await blockedOf(me).doc(otherUid).get()).exists;

  static Future<bool> hasBlockedMe(String otherUid) async =>
      (await blockedOf(otherUid).doc(me).get()).exists;

  static Future<void> blockUser(String otherUid) =>
      blockedOf(me).doc(otherUid).set({
        'uid': otherUid,
        'blockedAt': FieldValue.serverTimestamp(),
      });

  static Future<void> unblockUser(String otherUid) =>
      blockedOf(me).doc(otherUid).delete();
}

// ---------------- CONVERSATION ----------------

class RealChatScreen extends StatefulWidget {
  final String? otherUid; // one person
  final String? groupId; // or a group

  const RealChatScreen({super.key, this.otherUid, this.groupId});

  @override
  State<RealChatScreen> createState() => _RealChatScreenState();
}

class _RealChatScreenState extends State<RealChatScreen> {
  static const _reactions = ['👍', '❤️', '😂', '😮', '😢', '🔥'];

  final _text = TextEditingController();
  final _search = TextEditingController();
  final _people = People();

  late final String _chatId;
  Map<String, dynamic> _chat = {};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _messageSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _chatSub;
  Timer? _clock;

  List<MessageDoc>? _messages;
  DateTime? _clearedAt;
  String? _error;
  String? _replyText;
  MessageDoc? _editing;
  bool _busy = false;
  bool _searching = false;

  // Block state
  bool _blockedByMe = false;
  bool _blockedMe = false;

  // Typing
  final Map<String, Timestamp> _typingStamp = {};
  final Map<String, DateTime> _typingSeen = {};
  DateTime? _typedAt;
  bool _firstChat = true;

  bool get _isGroup => widget.groupId != null;

  List<String> get _members {
    if (!_isGroup) return [ChatService.me, widget.otherUid!]..sort();
    return List<String>.from(_chat['members'] as List? ?? const []);
  }

  @override
  void initState() {
    super.initState();
    _chatId = widget.groupId ?? ChatService.directId(widget.otherUid!);
    openChatId = _chatId;
    _people.addListener(_refresh);
    _listenMessages(60);
    _checkBlock();
    ChatService.loadFrequentEmojis().then((_) {
      if (mounted) setState(() {});
    });

    _chatSub = ChatService.chats.doc(_chatId).snapshots().listen(
      (snapshot) {
        final data = snapshot.data() ?? {};
        final typing = data['typing'] as Map<String, dynamic>? ?? {};

        for (final entry in typing.entries) {
          final stamp = entry.value;
          if (stamp is! Timestamp || entry.key == ChatService.me) continue;
          if (!_firstChat && _typingStamp[entry.key] != stamp) {
            _typingSeen[entry.key] = DateTime.now();
          }
          _typingStamp[entry.key] = stamp;
        }
        _typingSeen.removeWhere((uid, _) => !typing.containsKey(uid));
        _firstChat = false;

        final cleared =
            (data['cleared'] as Map<String, dynamic>?)?[ChatService.me];
        if (cleared is Timestamp) _clearedAt = cleared.toDate();

        if (mounted) setState(() => _chat = data);
      },
      onError: (_) {
        if (mounted) {
          setState(() => _error = 'You can no longer open this chat');
        }
      },
    );

    _clock = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
    ChatService.touch(_chatId, {'unread.${ChatService.me}': 0});
  }

  Future<void> _checkBlock() async {
    if (_isGroup || widget.otherUid == null) return;
    final mine = await ChatService.isBlockedByMe(widget.otherUid!);
    final theirs = await ChatService.hasBlockedMe(widget.otherUid!);
    if (mounted) {
      setState(() {
        _blockedByMe = mine;
        _blockedMe = theirs;
      });
    }
  }

  Future<void> _toggleBlock() async {
    final other = widget.otherUid;
    if (other == null) return;

    if (_blockedByMe) {
      final yes = await ChatService.confirm(
        context,
        'Are you sure you want to unblock this user?',
        'Unblock',
      );
      if (!yes || !mounted) return;
      await ChatService.unblockUser(other);
      if (mounted) {
        setState(() => _blockedByMe = false);
        _say('User unblocked');
      }
    } else {
      final yes = await ChatService.confirm(
        context,
        'Are you sure you want to block this user?',
        'Block',
      );
      if (!yes || !mounted) return;
      await ChatService.blockUser(other);
      if (mounted) {
        setState(() => _blockedByMe = true);
        _say('User blocked. Unblock anytime in Settings > Blocked users.');
      }
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _listenMessages(int limit) {
    _messageSub?.cancel();
    _messageSub = ChatService.chats
        .doc(_chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .listen(
      (snapshot) {
        if (!mounted) return;
        setState(() => _messages = snapshot.docs);

        if (snapshot.docs.isNotEmpty &&
            snapshot.docs.first.data()['senderId'] != ChatService.me) {
          ChatService.touch(_chatId, {'unread.${ChatService.me}': 0});
        }
      },
      onError: (e) {
        if (mounted) setState(() => _error = 'Could not load messages: $e');
      },
    );
  }

  @override
  void dispose() {
    if (openChatId == _chatId) openChatId = null;
    if (_typedAt != null) _stopTyping();
    _messageSub?.cancel();
    _chatSub?.cancel();
    _clock?.cancel();
    _people.dispose();
    _text.dispose();
    _search.dispose();
    super.dispose();
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  DateTime _date(Map<String, dynamic> data) =>
      (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();

  String _name(String uid) =>
      uid == ChatService.me ? 'You' : _people.of(uid)?.fullName ?? '...';

  // ----- typing -----

  void _onType(String value) {
    if (value.trim().isEmpty) {
      _stopTyping();
      return;
    }
    final now = DateTime.now();
    if (_typedAt != null && now.difference(_typedAt!).inSeconds < 3) return;
    _typedAt = now;
    ChatService.touch(
      _chatId,
      {'typing.${ChatService.me}': FieldValue.serverTimestamp()},
    );
  }

  void _stopTyping() {
    _typedAt = null;
    ChatService.touch(
      _chatId,
      {'typing.${ChatService.me}': FieldValue.delete()},
    );
  }

  String _typingText() {
    final now = DateTime.now();
    final names = [
      for (final entry in _typingSeen.entries)
        if (now.difference(entry.value).inSeconds < 6) entry.key,
    ];
    if (names.isEmpty) return '';
    if (!_isGroup) return 'typing...';
    if (names.length > 1) return '${names.length} people typing...';
    return '${_name(names.first)} is typing...';
  }

  // ----- sending -----

  Future<void> _deliver({
    String text = '',
    String imageUrl = '',
    bool sticker = false,
    bool bigEmoji = false,
  }) async {
    if (_blockedByMe || _blockedMe) return;
    if (_members.isEmpty) return;
    final reply = _replyText;
    setState(() => _replyText = null);

    await ChatService.send(
      _chatId,
      members: _members,
      isGroup: _isGroup,
      text: text,
      imageUrl: imageUrl,
      sticker: sticker,
      bigEmoji: bigEmoji,
      replyText: reply,
    );
  }

  Future<void> _send() async {
    if (_blockedByMe) {
      _say('You blocked this user. Unblock in Settings > Blocked users.');
      return;
    }
    if (_blockedMe) {
      _say('You can no longer message this user.');
      return;
    }

    final text = _text.text.trim();
    if (text.isEmpty || _members.isEmpty) return;

    final editing = _editing;
    _text.clear();
    setState(() => _editing = null);
    _stopTyping();

    try {
      if (editing != null) {
        await editing.reference.update({'text': text, 'edited': true});
        if (_messages?.first.id == editing.id) {
          await ChatService.touch(_chatId, {'lastMessage': text});
        }
      } else {
        await _deliver(text: text);
      }
    } catch (e) {
      if (mounted && _text.text.isEmpty) _text.text = text;
      _say('Not sent: $e');
    }
  }

  Future<void> _sendPhoto(ImageSource source) async {
    if (_blockedByMe || _blockedMe) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 75,
      maxWidth: 1080,
    );
    if (picked == null || !mounted) return;

    final caption = _text.text.trim();
    _text.clear();
    setState(() => _busy = true);

    try {
      final url = await ChatService.upload(File(picked.path), 'chat');
      await _deliver(text: caption, imageUrl: url);
    } catch (e) {
      _say('Picture not sent: $e');
    }

    if (mounted) setState(() => _busy = false);
  }

  Future<void> _openStickers() async {
    if (_blockedByMe || _blockedMe) return;
    final choice = await showModalBottomSheet<StickerChoice>(
      context: context,
      backgroundColor: Colors.white,
      builder: (_) => const StickerSheet(),
    );
    if (choice == null || !mounted) return;

    try {
      if (choice.url != null) {
        await _deliver(imageUrl: choice.url!, sticker: true);
      } else {
        await _deliver(text: choice.emoji!, bigEmoji: true);
      }
    } catch (e) {
      _say('Sticker not sent: $e');
    }
  }

  void _attach() {
    Widget item(
      BuildContext sheet,
      IconData icon,
      String label,
      VoidCallback action,
    ) {
      return ListTile(
        leading: Icon(icon),
        title: Text(label),
        onTap: () {
          Navigator.pop(sheet);
          action();
        },
      );
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item(sheet, Icons.emoji_emotions_outlined, 'Stickers',
                _openStickers),
            item(sheet, Icons.photo_outlined, 'Gallery',
                () => _sendPhoto(ImageSource.gallery)),
            item(sheet, Icons.photo_camera_outlined, 'Camera',
                () => _sendPhoto(ImageSource.camera)),
            if (!_isGroup)
              item(sheet, Icons.sports_esports_outlined, 'Games',
                  _openGames),
          ],
        ),
      ),
    );
  }

  // ----- games -----

  // The list of games: type, icon, name, short description
  static const _gameList = [
    ('ludo', '🎲', 'Naija Ludo', 'Two dice, four seeds'),
    ('ayo', '🌰', 'Ayò Ọlọ́pọ́n', 'The Yoruba seed game'),
    ('draughts', '⚫', 'Draughts', '10 x 10 board'),
    ('chess', '♟️', 'Chess', 'Play live with your friend'),
    ('pool', '🎱', '8 Pool', 'Take turns to pot the balls'),
    ('archery', '🏹', 'Archery', '5 arrows each'),
    ('basketball', '🏀', 'Basketball', '5 shots each'),
    ('tictactoe', '❌', 'Tic Tac Toe', 'Three in a row'),
    ('whot', '🃏', 'Whot', 'Naija card game'),
    ('crazy8', '🎴', 'Crazy Eights', 'Finish your cards first'),
    ('four', '🔴', 'Four in a Row', 'Drop discs, connect four'),
    ('penalty', '⚽', 'Penalty Shootout', 'Shoot and save'),
    ('darts', '🎯', 'Darts', 'Highest score wins'),
    ('golf', '⛳', 'Mini Golf', '5 holes, fewest strokes'),
  ];

  void _openGames() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Games',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              for (final (type, icon, name, about) in _gameList)
                ListTile(
                  leading: Text(icon, style: const TextStyle(fontSize: 26)),
                  title: Text(name),
                  subtitle: Text(about),
                  trailing: IconButton(
                    tooltip: 'How to play',
                    icon: const Icon(Icons.help_outline),
                    onPressed: () => showHowToPlay(context, type),
                  ),
                  onTap: () {
                    Navigator.pop(sheet);
                    _startGame(type, '$icon $name');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startGame(String type, String label) async {
    try {
      final friend = widget.otherUid!;
      final String id;
      if (type == 'chess') {
        id = await createChessGame(friend);
      } else if (type == 'pool') {
        id = await createPoolGame(friend);
      } else if (type == 'archery' || type == 'basketball') {
        id = await createTargetGame(type, friend);
      } else if (const ['ludo', 'ayo', 'draughts'].contains(type)) {
        id = await createBoardGame(type, friend);
      } else if (const ['four', 'penalty', 'darts', 'golf'].contains(type)) {
        id = await createArcadeGame(type, friend);
      } else {
        id = await createTurnGame(type, friend);
      }
      await ChatService.send(
        _chatId,
        members: _members,
        isGroup: false,
        text: '$label invite',
        gameId: id,
      );
      _openGame(id);
    } catch (e) {
      _say('Could not start the game: $e');
    }
  }

  void _openGame(String id) {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GameScreen(gameId: id)),
    );
  }

  // ----- pinned messages -----

  Future<void> _togglePin(MessageDoc message) async {
    final pinned = _chat['pinnedMessageId'] == message.id;
    final data = message.data();
    final text = (data['text'] as String? ?? '').trim();
    final preview = text.isNotEmpty
        ? text
        : data['sticker'] == true
            ? 'Sticker'
            : (data['imageUrl'] as String? ?? '').isNotEmpty
                ? '📷 Photo'
                : 'Message';

    try {
      if (pinned) {
        await ChatService.chats.doc(_chatId).update({
          'pinnedMessageId': FieldValue.delete(),
          'pinnedText': FieldValue.delete(),
          'pinnedSenderId': FieldValue.delete(),
          'pinnedAt': FieldValue.delete(),
        });
        _say('Message unpinned');
      } else {
        await ChatService.chats.doc(_chatId).update({
          'pinnedMessageId': message.id,
          'pinnedText': preview,
          'pinnedSenderId': data['senderId'] ?? '',
          'pinnedAt': FieldValue.serverTimestamp(),
        });
        _say('Message pinned');
      }
    } catch (e) {
      _say('Could not pin: $e');
    }
  }

  Widget _pinnedBar() {
    final text = _chat['pinnedText'] as String? ?? 'Pinned message';
    final senderId = _chat['pinnedSenderId'] as String? ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFFF5F5F5),
        border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Row(
        children: [
          const Icon(Icons.push_pin, size: 16, color: Colors.black87),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  senderId.isNotEmpty
                      ? 'Pinned by ${_name(senderId)}'
                      : 'Pinned message',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () async {
              try {
                await ChatService.chats.doc(_chatId).update({
                  'pinnedMessageId': FieldValue.delete(),
                  'pinnedText': FieldValue.delete(),
                  'pinnedSenderId': FieldValue.delete(),
                  'pinnedAt': FieldValue.delete(),
                });
              } catch (e) {
                _say('Could not unpin: $e');
              }
            },
          ),
        ],
      ),
    );
  }

  // ----- actions on one message -----

  Future<void> _react(MessageDoc message, String emoji) async {
    final reactions =
        message.data()['reactions'] as Map<String, dynamic>? ?? {};
    final same = reactions[ChatService.me] == emoji;
    try {
      await message.reference.update({
        'reactions.${ChatService.me}': same ? FieldValue.delete() : emoji,
      });
      if (!same) {
        await ChatService.rememberEmoji(emoji);
        if (mounted) setState(() {});
      }
    } catch (e) {
      _say('Could not react: $e');
    }
  }

  // Custom built-in emoji picker (no external package, no crash)
  Future<void> _pickEmoji(MessageDoc message) async {
    final emoji = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheet) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final frequent = ChatService.frequentEmojis;

            void pick(String e) {
              Navigator.pop(sheet, e);
            }

            return Material(
              color: Colors.transparent,
              child: Container(
                height: MediaQuery.of(sheet).size.height * 0.72,
                decoration: const BoxDecoration(
                  color: Color(0xFFD6D6D6),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade600,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Frequently used section
                      if (frequent.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Frequently used',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.black54,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 54,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            itemCount: frequent.length,
                            itemBuilder: (_, i) {
                              final e = frequent[i];
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: GestureDetector(
                                  onTap: () => pick(e),
                                  child: Container(
                                    width: 50,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      e,
                                      style: const TextStyle(fontSize: 26),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Divider(height: 1, color: Color(0xFFBFBFBF)),
                      ],

                      // All emojis grid (7 columns, like your screenshot)
                      Expanded(
                        child: GridView.builder(
                          padding: const EdgeInsets.all(12),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 0.95,
                          ),
                          itemCount: kAllEmojis.length,
                          itemBuilder: (context, index) {
                            final emoji = kAllEmojis[index];
                            return GestureDetector(
                              onTap: () => pick(emoji),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 27),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (emoji != null && mounted) await _react(message, emoji);
  }

  Future<void> _removeReaction(MessageDoc message) async {
    try {
      await message.reference.update({
        'reactions.${ChatService.me}': FieldValue.delete(),
      });
    } catch (e) {
      _say('Could not remove reaction: $e');
    }
  }

  // Who reacted. Tap your own to remove it.
  void _showReactions(MessageDoc message) {
    final reactions =
        message.data()['reactions'] as Map<String, dynamic>? ?? {};

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final entry in reactions.entries)
                ListTile(
                  leading: chatAvatar(
                    _people.of(entry.key)?.profilePictureUrl,
                    radius: 18,
                  ),
                  title: Text(_name(entry.key)),
                  subtitle: entry.key == ChatService.me
                      ? const Text('Tap to remove')
                      : null,
                  trailing: Text(
                    '${entry.value}',
                    style: const TextStyle(fontSize: 24),
                  ),
                  onTap: entry.key == ChatService.me
                      ? () {
                          Navigator.pop(sheet);
                          _removeReaction(message);
                        }
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Tap a shared post to open it
  Future<void> _openPost(String postId) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('posts')
          .doc(postId)
          .get();
      if (!mounted) return;
      if (!doc.exists) {
        _say('This post was deleted');
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              title: const Text('Post'),
            ),
            body: SingleChildScrollView(
              child: WayvPostCard(post: Post.fromDoc(doc)),
            ),
          ),
        ),
      );
    } catch (e) {
      _say('Could not open post: $e');
    }
  }

  Future<void> _saveSticker(String url) async {
    try {
      await addFavorite(url);
      _say('Added to favorites');
    } catch (e) {
      _say('Could not save sticker: $e');
    }
  }

  // Tap a sticker to see it big and keep it
  void _viewSticker(String url) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        content: Image.network(url, width: 220, height: 220),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialog);
              _saveSticker(url);
            },
            icon: const Icon(Icons.star, color: Colors.black),
            label: const Text(
              'Add to favorites',
              style: TextStyle(color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteForMe(MessageDoc message) async {
    try {
      await message.reference.update({
        'deletedFor': FieldValue.arrayUnion([ChatService.me]),
      });
    } catch (e) {
      _say('Could not delete: $e');
    }
  }

  Future<void> _deleteForEveryone(MessageDoc message) async {
    final data = message.data();
    final url = data['imageUrl'] as String? ?? '';
    final newest = _messages?.first.id == message.id;

    try {
      await message.reference.update({
        'deleted': true,
        'text': '',
        'imageUrl': '',
        'replyText': null,
        'reactions': <String, dynamic>{},
      });
      if (_chat['pinnedMessageId'] == message.id) {
        await ChatService.chats.doc(_chatId).update({
          'pinnedMessageId': FieldValue.delete(),
          'pinnedText': FieldValue.delete(),
          'pinnedSenderId': FieldValue.delete(),
          'pinnedAt': FieldValue.delete(),
        });
      }
      if (newest) {
        await ChatService.touch(
          _chatId,
          {'lastMessage': 'Message deleted'},
        );
      }
      // Stickers stay, because they can be sent again
      if (url.isNotEmpty && data['sticker'] != true) {
        final name = Uri.parse(url).pathSegments.last;
        // A shared post keeps its picture
        if (!name.startsWith('chat_')) return;
        await Supabase.instance.client.storage
            .from('avatars')
            .remove(['${ChatService.me}/$name']);
      }
    } catch (e) {
      _say('Could not delete: $e');
    }
  }

  void _actions(MessageDoc message) {
    final data = message.data();
    final mine = data['senderId'] == ChatService.me;
    final gone = data['deleted'] == true;
    final text = data['text'] as String? ?? '';
    final url = data['imageUrl'] as String? ?? '';
    final sticker = data['sticker'] == true;
    final myReaction =
        (data['reactions'] as Map<String, dynamic>?)?[ChatService.me];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (sheet) {
        Widget item(
          IconData icon,
          String label,
          VoidCallback action, {
          Color? color,
        }) {
          return ListTile(
            dense: true,
            leading: Icon(icon, color: color),
            title: Text(label, style: TextStyle(color: color)),
            onTap: () {
              Navigator.pop(sheet);
              action();
            },
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!gone)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final emoji in _reactions)
                          GestureDetector(
                            onTap: () {
                              Navigator.pop(sheet);
                              _react(message, emoji);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: myReaction == emoji
                                    ? const Color(0xFFE5E5E5)
                                    : null,
                              ),
                              child: Text(
                                emoji,
                                style: const TextStyle(fontSize: 28),
                              ),
                            ),
                          ),
                        GestureDetector(
                          onTap: () {
                            Navigator.pop(sheet);
                            _pickEmoji(message);
                          },
                          child: const CircleAvatar(
                            radius: 18,
                            backgroundColor: Color(0xFFF1F1F1),
                            child: Icon(Icons.add, color: Colors.black),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!gone && myReaction != null)
                  item(Icons.remove_circle_outline, 'Remove my reaction', () {
                    _removeReaction(message);
                  }),
                if (!gone)
                  item(Icons.reply, 'Reply', () {
                    setState(() {
                      _editing = null;
                      _replyText = sticker
                          ? 'Sticker'
                          : text.isEmpty
                              ? '📷 Photo'
                              : text;
                    });
                  }),
                if (!gone && text.isNotEmpty)
                  item(Icons.copy_outlined, 'Copy', () {
                    Clipboard.setData(ClipboardData(text: text));
                  }),
                if (!gone)
                  item(
                    _chat['pinnedMessageId'] == message.id
                        ? Icons.push_pin
                        : Icons.push_pin_outlined,
                    _chat['pinnedMessageId'] == message.id
                        ? 'Unpin message'
                        : 'Pin message',
                    () => _togglePin(message),
                  ),
                if (!gone && sticker)
                  item(Icons.star_border, 'Add to favorites', () {
                    _saveSticker(url);
                  }),
                if (!gone && mine && text.isNotEmpty && data['bigEmoji'] != true)
                  item(Icons.edit_outlined, 'Edit message', () {
                    setState(() {
                      _replyText = null;
                      _editing = message;
                      _text.text = text;
                    });
                  }),
                item(Icons.visibility_off_outlined, 'Delete for me', () {
                  _deleteForMe(message);
                }),
                if (mine && !gone)
                  item(
                    Icons.delete_outline,
                    'Delete for everyone',
                    () => _deleteForEveryone(message),
                    color: Colors.red,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _menu(String choice) async {
    if (choice == 'search') {
      setState(() => _searching = true);
      _listenMessages(300);
    } else if (choice == 'info') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GroupInfoScreen(groupId: _chatId)),
      );
    } else if (choice == 'block') {
      await _toggleBlock();
    } else if (choice == 'clear') {
      final yes = await ChatService.confirm(
        context,
        'Clear this chat for you?',
        'Clear',
      );
      if (!yes || !mounted) return;
      setState(() => _clearedAt = DateTime.now());
      await ChatService.clear(_chatId);
    } else if (choice == 'delete') {
      final yes = await ChatService.confirm(
        context,
        'Delete this chat for you?',
        'Delete',
      );
      if (!yes || !mounted) return;
      await ChatService.hide(_chatId);
      if (mounted) Navigator.pop(context);
    }
  }

  void _openImage(String url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: Center(child: InteractiveViewer(child: Image.network(url))),
        ),
      ),
    );
  }

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    if (DateUtils.isSameDay(date, now)) return 'Today';
    if (DateUtils.isSameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  // My messages that someone has not read yet
  Set<String> _unseen(List<MessageDoc> messages) {
    final unread = _chat['unread'] as Map<String, dynamic>? ?? {};
    final result = <String>{};

    for (final uid in _members) {
      if (uid == ChatService.me) continue;
      var left = (unread[uid] as num?)?.toInt() ?? 0;
      for (final message in messages) {
        if (left <= 0) break;
        final sender = message.data()['senderId'];
        if (sender == uid) continue;
        left--;
        if (sender == ChatService.me) result.add(message.id);
      }
    }
    return result;
  }

  Widget _bubble(MessageDoc message, bool seen) {
    final data = message.data();

    // Notes like "Ada left the group" sit in the middle
    if (data['system'] == true) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Text(
            data['text'] as String? ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.black45),
          ),
        ),
      );
    }

    final sender = data['senderId'] as String? ?? '';
    final mine = sender == ChatService.me;
    final gone = data['deleted'] == true;
    final text = data['text'] as String? ?? '';
    final url = data['imageUrl'] as String? ?? '';
    final reply = data['replyText'] as String?;
    final postId = data['postId'] as String?;
    final gameId = data['gameId'] as String?;
    final sticker = data['sticker'] == true && !gone;
    final bigEmoji = data['bigEmoji'] == true && !gone;
    final bare = sticker || bigEmoji;
    final dark = mine && !bare;
    final soft = dark ? Colors.white60 : Colors.black45;
    final reactions = data['reactions'] as Map<String, dynamic>? ?? {};

    final counts = <String, int>{};
    for (final emoji in reactions.values) {
      counts['$emoji'] = (counts['$emoji'] ?? 0) + 1;
    }

    final content = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.74,
      ),
      padding: bare
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: bare
          ? null
          : BoxDecoration(
              color: mine ? Colors.black : const Color(0xFFF1F1F1),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 4),
                bottomRight: Radius.circular(mine ? 4 : 18),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isGroup && !mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                _name(sender),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          if (reply != null && reply.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '↪ $reply',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: soft, fontSize: 11),
              ),
            ),
          if (gone)
            Text(
              '🚫 This message was deleted',
              style: TextStyle(
                color: soft,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
          if (sticker)
            GestureDetector(
              onTap: () => _viewSticker(url),
              child: Image.network(
                url,
                width: 140,
                height: 140,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined, size: 50),
              ),
            )
          else if (url.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: GestureDetector(
                onTap: () =>
                    postId == null ? _openImage(url) : _openPost(postId),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    url,
                    width: 220,
                    height: 240,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.broken_image_outlined, size: 50),
                  ),
                ),
              ),
            ),
          if (text.isNotEmpty)
            Text(
              text,
              style: TextStyle(
                color: dark ? Colors.white : Colors.black,
                fontSize: bigEmoji ? 64 : 14,
                height: 1.4,
              ),
            ),
          if (gameId != null && !gone)
            TextButton.icon(
              onPressed: () => _openGame(gameId),
              icon: Icon(
                Icons.sports_esports_outlined,
                color: dark ? Colors.white : Colors.black,
              ),
              label: Text(
                'Open game',
                style: TextStyle(
                  color: dark ? Colors.white : Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (data['edited'] == true && !gone)
                Text('Edited  ', style: TextStyle(color: soft, fontSize: 9)),
              Text(
                TimeOfDay.fromDateTime(_date(data)).format(context),
                style: TextStyle(color: soft, fontSize: 9),
              ),
              if (mine && !gone) ...[
                const SizedBox(width: 4),
                Icon(
                  message.metadata.hasPendingWrites
                      ? Icons.schedule
                      : seen
                          ? Icons.done_all
                          : Icons.done,
                  size: 14,
                  color: soft,
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _actions(message),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment:
              mine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (_isGroup && !mine) ...[
              chatAvatar(_people.of(sender)?.profilePictureUrl, radius: 14),
              const SizedBox(width: 6),
            ],
            Column(
              crossAxisAlignment:
                  mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                content,
                if (counts.isNotEmpty)
                  GestureDetector(
                    onTap: () => _showReactions(message),
                    child: Container(
                    margin: const EdgeInsets.only(top: 3),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE5E5E5)),
                    ),
                    child: Text(
                      counts.entries
                          .map((e) =>
                              e.value > 1 ? '${e.key} ${e.value}' : e.key)
                          .join('  '),
                      style: const TextStyle(fontSize: 13),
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

  Widget _list() {
    if (_error != null) return Center(child: Text(_error!));

    final all = _messages;
    if (all == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.black),
      );
    }

    final query = _searching ? _search.text.trim().toLowerCase() : '';
    final messages = all.where((message) {
      final data = message.data();
      final deletedFor = data['deletedFor'] as List? ?? const [];
      if (deletedFor.contains(ChatService.me)) return false;
      if (_clearedAt != null && !_date(data).isAfter(_clearedAt!)) {
        return false;
      }
      return query.isEmpty ||
          (data['text'] as String? ?? '').toLowerCase().contains(query);
    }).toList();

    if (messages.isEmpty) {
      return Center(
        child: Text(query.isEmpty ? 'Say hi 👋' : 'Nothing found'),
      );
    }

    final unseen = _unseen(all);

    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(14),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        final date = _date(message.data());
        final newDay = index == messages.length - 1 ||
            !DateUtils.isSameDay(date, _date(messages[index + 1].data()));

        return Column(
          key: ValueKey(message.id),
          children: [
            if (newDay)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  _dayLabel(date),
                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ),
            _bubble(message, !unseen.contains(message.id)),
          ],
        );
      },
    );
  }

  Widget _composer() {
    final blocked = _blockedByMe || _blockedMe;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Column(
        children: [
          if (_busy) const LinearProgressIndicator(color: Colors.black),
          if (_editing != null || _replyText != null)
            Row(
              children: [
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _editing != null
                        ? 'Editing message'
                        : 'Reply: $_replyText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() {
                    if (_editing != null) _text.clear();
                    _editing = null;
                    _replyText = null;
                  }),
                ),
              ],
            ),
          if (blocked)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _blockedByMe
                    ? 'You blocked this user. Unblock in Settings > Blocked users.'
                    : 'You cannot message this user.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
            )
          else
            Row(
              children: [
                IconButton(
                  onPressed: _busy ? null : _attach,
                  icon: const Icon(Icons.add_circle_outline, color: Colors.black),
                ),
                Expanded(
                  child: TextField(
                    controller: _text,
                    onChanged: _onType,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                    decoration: InputDecoration(
                      hintText: 'Write a message...',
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
                  onTap: _send,
                  child: const CircleAvatar(
                    radius: 22,
                    backgroundColor: Colors.black,
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _title() {
    final person = _isGroup ? null : _people.of(widget.otherUid!);
    final name = _isGroup
        ? _chat['name'] as String? ?? 'Group'
        : person?.fullName ?? '';
    final picture = _isGroup
        ? _chat['photoUrl'] as String?
        : person?.profilePictureUrl;

    var status = _typingText();
    if (status.isEmpty) {
      status = _isGroup
          ? '${_members.length} members'
          : _people.status(widget.otherUid!);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _isGroup
              ? GroupInfoScreen(groupId: _chatId)
              : UserProfileScreen(uid: widget.otherUid!),
        ),
      ),
      child: Row(
        children: [
          chatAvatar(
            picture,
            radius: 19,
            icon: _isGroup ? Icons.groups : Icons.person,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (status.isNotEmpty)
                  Text(
                    status,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _bar() {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 0,
      titleSpacing: 0,
      title: _searching
          ? TextField(
              controller: _search,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search messages',
                border: InputBorder.none,
              ),
            )
          : _title(),
      actions: [
        if (_searching)
          IconButton(
            icon: const Icon(Icons.close),
            // First tap clears the words, the next one closes search
            onPressed: () {
              if (_search.text.isNotEmpty) {
                setState(_search.clear);
                return;
              }
              setState(() => _searching = false);
              _listenMessages(60);
            },
          )
        else
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'search', child: Text('Search')),
              if (_isGroup)
                const PopupMenuItem(value: 'info', child: Text('Group info')),
              if (!_isGroup)
                PopupMenuItem(
                  value: 'block',
                  child: Text(_blockedByMe ? 'Unblock user' : 'Block user'),
                ),
              const PopupMenuItem(value: 'clear', child: Text('Clear chat')),
              const PopupMenuItem(value: 'delete', child: Text('Delete chat')),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tight = MediaQuery.of(context).orientation == Orientation.landscape &&
        MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: tight && !_searching ? null : _bar(),
      body: SafeArea(
        child: Column(
          children: [
            if ((_chat['pinnedMessageId'] as String?)?.isNotEmpty == true)
              _pinnedBar(),
            Expanded(child: _list()),
            _composer(),
          ],
        ),
      ),
    );
  }
}
