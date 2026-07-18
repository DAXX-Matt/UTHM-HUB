import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'app_theme.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'ui_helper.dart';
import 'chat_screen.dart';
import 'app_bottom_bar.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _store = FirestoreService();
  final _search = TextEditingController();
  String _query = '';
  Timer? _presenceTicker;
  Set<String> _blocked = {};
  StreamSubscription<Set<String>>? _blockSub;

  @override
  void initState() {
    super.initState();
    _presenceTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    // Conversations with people I've blocked are hidden from the list.
    _blockSub = _store.myBlockedUsers().listen((s) {
      if (mounted) setState(() => _blocked = s);
    });
  }

  @override
  void dispose() {
    _presenceTicker?.cancel();
    _blockSub?.cancel();
    _search.dispose();
    super.dispose();
  }

  String _listTime(Timestamp? ts) {
    if (ts == null) return '';
    final dt = ts.toDate();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    if (day == today) return DateFormat('h:mm a').format(dt);
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    if (now.year == dt.year) return DateFormat('d MMM').format(dt);
    return DateFormat('d/M/yy').format(dt);
  }

  Widget _preview(String? lastMessage, bool unread) {
    final text = (lastMessage ?? '').trim();
    IconData? icon;
    String label = text.isEmpty ? 'Start the conversation' : text;
    if (text == '📷 Photo') {
      icon = Iconsax.gallery;
      label = 'Photo';
    } else if (text == '📍 Location') {
      icon = Iconsax.location;
      label = 'Location';
    }
    final style = TextStyle(
      fontSize: 13,
      color: unread ? AppColors.text : AppColors.grey,
      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
    );
    if (icon == null) {
      return Text(label,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: unread ? AppColors.accent : AppColors.grey),
        const SizedBox(width: 4),
        Flexible(
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.chats),
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            icon: const Icon(Icons.done_all),
            onPressed: () async {
              try {
                await _store.markAllChatsRead();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    duration: Duration(milliseconds: 900),
                    content: Text('All conversations marked as read')));
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('Failed: $e')));
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // ---------- SEARCH ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search conversations...',
                prefixIcon: const Padding(
                  padding: EdgeInsets.all(12),
                  child: ImageIcon(AssetImage('assets/images/search.png'),
                      size: 20),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          // ---------- LIST ----------
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _store.myChats(uid),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) return _emptyState();

                docs.sort((a, b) {
                  final ta = (a.data() as Map)['lastMessageTime'] as Timestamp?;
                  final tb = (b.data() as Map)['lastMessageTime'] as Timestamp?;
                  return (tb?.millisecondsSinceEpoch ?? 0)
                      .compareTo(ta?.millisecondsSinceEpoch ?? 0);
                });

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    final participants =
                        List<String>.from(data['participants'] ?? []);
                    final names = Map<String, dynamic>.from(
                        data['participantNames'] ?? {});
                    final uc =
                        Map<String, dynamic>.from(data['unreadCount'] ?? {});
                    final unread = ((uc[uid] ?? 0) as num).toInt();
                    final otherUid = participants.firstWhere((p) => p != uid,
                        orElse: () => '');
                    // Broken/legacy chat docs without a valid partner:
                    // hide them instead of crashing the list.
                    if (otherUid.trim().isEmpty) {
                      return const SizedBox.shrink();
                    }
                    // Hide conversations with users I've blocked.
                    if (_blocked.contains(otherUid)) {
                      return const SizedBox.shrink();
                    }
                    final storedName = FirestoreService.displayName(
                        names[otherUid]?.toString());
                    final time =
                        _listTime(data['lastMessageTime'] as Timestamp?);

                    return StreamBuilder<AppUser?>(
                      stream: _store.userStream(otherUid),
                      builder: (context, userSnap) {
                        final u = userSnap.data;
                        final name = u != null
                            ? FirestoreService.displayName(u.name)
                            : storedName;
                        final photo = u?.profilePictureUrl ?? '';
                        final online = u?.isReallyOnline ?? false;

                        if (_query.isNotEmpty &&
                            !name.toLowerCase().contains(_query)) {
                          return const SizedBox.shrink();
                        }

                        final tile = _chatTile(
                          context: context,
                          chatDocId: docs[i].id,
                          otherUid: otherUid,
                          name: name,
                          photo: photo,
                          online: online,
                          lastMessage: data['lastMessage']?.toString(),
                          time: time,
                          unread: unread,
                        );
                        return Dismissible(
                          key: ValueKey('chat_${docs[i].id}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 22),
                            child:
                                const Icon(Icons.delete, color: Colors.white),
                          ),
                          confirmDismiss: (_) =>
                              _confirmDeleteDismiss(context, docs[i].id, name),
                          child: tile,
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chatTile({
    required BuildContext context,
    required String chatDocId,
    required String otherUid,
    required String name,
    required String photo,
    required bool online,
    required String? lastMessage,
    required String time,
    required int unread,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            if (otherUid.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Cannot open this conversation.')));
              return;
            }
            if (!await requireCompleteProfile(context)) return;
            if (!context.mounted) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  chatId: chatDocId,
                  title: name,
                  otherUid: otherUid,
                  otherName: name,
                ),
              ),
            );
          },
          onLongPress: () => _confirmDeleteChat(context, chatDocId, name),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // ---------- AVATAR + PRESENCE DOT ----------
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.accent.withValues(alpha: 0.12),
                      backgroundImage: photo.isNotEmpty
                          ? CachedNetworkImageProvider(photo)
                          : null,
                      child: photo.isEmpty
                          ? const Icon(Iconsax.user,
                              color: AppColors.accent, size: 24)
                          : null,
                    ),
                    // green = online, grey = offline (always visible)
                    Positioned(
                      right: 1,
                      bottom: 1,
                      child: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color:
                              online ? AppColors.online : Colors.grey.shade400,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                // ---------- NAME + PREVIEW ----------
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight:
                                unread > 0 ? FontWeight.w800 : FontWeight.w600,
                            color: AppColors.text,
                          )),
                      const SizedBox(height: 3),
                      _preview(lastMessage, unread > 0),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // ---------- TIME + BADGE ----------
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(time,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              unread > 0 ? FontWeight.w700 : FontWeight.w400,
                          color: unread > 0 ? AppColors.accent : AppColors.grey,
                        )),
                    const SizedBox(height: 6),
                    unread > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(unread > 9 ? '9+' : '$unread',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold)),
                          )
                        : const SizedBox(height: 18),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------- DELETE CHAT ----------
  void _confirmDeleteChat(BuildContext context, String chatId, String name) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            ListTile(
              leading: const Icon(Iconsax.trash, color: Colors.red),
              title: Text('Delete chat with $name',
                  style: const TextStyle(color: Colors.red)),
              subtitle: const Text('All messages will be removed permanently'),
              onTap: () {
                Navigator.pop(c);
                _deleteChat(context, chatId, name);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // For swipe-to-delete: confirm, delete, and tell Dismissible whether to
  // remove the row (true) or snap it back (false).
  Future<bool> _confirmDeleteDismiss(
      BuildContext context, String chatId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete Conversation'),
        content: Text(
            'Delete the entire conversation with $name? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    try {
      await _store.deleteChat(chatId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Conversation deleted')));
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
      return false;
    }
  }

  Future<void> _deleteChat(
      BuildContext context, String chatId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete Conversation'),
        content: Text(
            'Delete the entire conversation with $name? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _store.deleteChat(chatId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Conversation deleted')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
    }
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Iconsax.messages_2,
                size: 48, color: AppColors.accent),
          ),
          const SizedBox(height: 16),
          const Text('No conversations yet',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Chat with a seller in the Marketplace or a provider in Services to get started.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.grey),
            ),
          ),
        ],
      ),
    );
  }
}
