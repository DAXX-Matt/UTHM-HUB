import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'app_theme.dart';
import 'photo_view_screen.dart';
import 'report_dialog.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String title;
  final String otherUid;
  final String otherName;
  final String? initialText;
  const ChatScreen({
    super.key,
    required this.chatId,
    required this.title,
    required this.otherUid,
    required this.otherName,
    this.initialText,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _store = FirestoreService();
  final _msgCtrl = TextEditingController();
  final _editCtrl = TextEditingController();
  final _me = FirebaseAuth.instance.currentUser!;
  bool _ready = false;
  bool _busy = false;
  bool _canSend = false;
  String _title = '';
  int _lastMarkedCount = -1;
  Timer? _presenceTicker;
  StreamSubscription<DocumentSnapshot>? _chatSub;
  bool _otherTyping = false;
  bool _amTyping = false;
  bool _iBlockedThem = false;
  StreamSubscription<Set<String>>? _blockSub;

  // Streams are created ONCE and reused across every rebuild. Creating a new
  // .snapshots() stream inside build() makes StreamBuilder re-subscribe on each
  // setState, which flashes its loading spinner -> the blinking/stutter.
  late final Stream<QuerySnapshot> _messagesStream =
      _store.getMessages(widget.chatId);
  late final Stream<AppUser?> _otherUserStream =
      _store.userStream(widget.otherUid);

  @override
  void initState() {
    super.initState();
    _title = FirestoreService.displayName(widget.title);
    _msgCtrl.text = widget.initialText ?? '';
    _canSend = _msgCtrl.text.trim().isNotEmpty;
    _msgCtrl.addListener(() {
      final v = _msgCtrl.text.trim().isNotEmpty;
      if (v != _canSend) setState(() => _canSend = v);
      if (v != _amTyping) {
        _amTyping = v;
        _store.setTyping(widget.chatId, v);
      }
    });
    _presenceTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    // Track whether I have blocked the other person (live).
    _blockSub = _store.myBlockedUsers().listen((set) {
      final v = set.contains(widget.otherUid);
      if (mounted && v != _iBlockedThem) setState(() => _iBlockedThem = v);
    });
    _init();
  }

  Future<void> _toggleBlock() async {
    final blocking = !_iBlockedThem;
    try {
      await _store.toggleBlockUser(widget.otherUid, blocking);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(blocking ? 'User blocked.' : 'User unblocked.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _init() async {
    try {
      await _store.ensureChat(
          chatId: widget.chatId,
          otherUid: widget.otherUid,
          otherName: widget.otherName);
      await _store.markMessagesRead(widget.chatId);
      // Typing listener starts only AFTER the chat doc exists
      // (listening earlier hits permission-denied and crashed the app).
      _chatSub = FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.chatId)
          .snapshots()
          .listen((d) {
        final t = Map<String, dynamic>.from((d.data() ?? {})['typing'] ?? {});
        final v = t[widget.otherUid] == true;
        if (mounted && v != _otherTyping) setState(() => _otherTyping = v);
      }, onError: (_) {});
      final other = await _store.getUser(widget.otherUid);
      if (!mounted) return;
      setState(() {
        if (other != null) _title = FirestoreService.displayName(other.name);
        _ready = true;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Cannot open chat: $e')));
        Navigator.pop(context);
      }
    }
  }

  @override
  void dispose() {
    if (_amTyping) _store.setTyping(widget.chatId, false);
    _chatSub?.cancel();
    _blockSub?.cancel();
    _presenceTicker?.cancel();
    _msgCtrl.dispose();
    _editCtrl.dispose();
    super.dispose();
  }

  // ---------- PROFILE POPUP ----------
  void _showProfileSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => StreamBuilder<AppUser?>(
        stream: _store.userStream(widget.otherUid),
        builder: (c, snap) {
          final u = snap.data;
          // Respect the other user's "Profile visible" privacy toggle.
          if (u != null && !u.profileVisible) {
            return _privateProfileSheet();
          }
          final name =
              u != null ? FirestoreService.displayName(u.name) : _title;
          final photo = u?.profilePictureUrl ?? '';
          final online = u?.isReallyOnline ?? false;
          final statusText = online ? 'Online' : (u?.lastSeenText ?? 'Offline');
          final faculty = (u?.faculty ?? '').isEmpty ? '-' : u!.faculty;
          final year = (u?.yearOfStudy ?? '').isEmpty ? '-' : u!.yearOfStudy;
          final bio = (u?.bio ?? '').isEmpty ? 'No bio yet.' : u!.bio;
          final rating = u?.rating ?? 0.0;
          final totalRatings = u?.totalRatings ?? 0;

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ---------- HEADER ----------
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        colors: [AppColors.darkBlue, Color(0xFF12407A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(28)),
                  ),
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                  child: Column(
                    children: [
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                            color: Colors.white30,
                            borderRadius: BorderRadius.circular(2)),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.4),
                              width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 44,
                          backgroundColor: Colors.white24,
                          backgroundImage:
                              photo.isNotEmpty ? NetworkImage(photo) : null,
                          child: photo.isEmpty
                              ? const Icon(Iconsax.user,
                                  size: 40, color: Colors.white)
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: online ? AppColors.online : Colors.grey,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(statusText,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // ---------- BODY ----------
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _infoCard(Iconsax.teacher, 'Faculty', faculty),
                          const SizedBox(width: 12),
                          _infoCard(Iconsax.calendar, 'Year', year),
                          const SizedBox(width: 12),
                          _infoCard(Icons.star_rounded, 'Rating',
                              '${rating.toStringAsFixed(1)} ($totalRatings)'),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('ABOUT',
                            style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade600)),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(bio,
                            style: const TextStyle(
                                fontSize: 14,
                                height: 1.4,
                                color: AppColors.text)),
                      ),
                      const SizedBox(height: 18),
                      TextButton.icon(
                        icon: const Icon(Iconsax.flag,
                            size: 16, color: Colors.red),
                        label: const Text('Report spam & abuse',
                            style: TextStyle(color: Colors.red, fontSize: 13)),
                        onPressed: () {
                          Navigator.pop(c);
                          showReportDialog(context,
                              targetUid: widget.otherUid, targetName: name);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _privateProfileSheet() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child:
                const Icon(Iconsax.lock_1, size: 40, color: AppColors.accent),
          ),
          const SizedBox(height: 16),
          const Text('This profile is private',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text(
            'This user has chosen to hide their profile details.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.grey),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(IconData icon, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: AppColors.accent),
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(fontSize: 10, color: AppColors.grey)),
            const SizedBox(height: 2),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Future<void> _runAction(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _sendText() {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _store.sendMessage(widget.chatId, text, widget.otherUid);
    _msgCtrl.clear();
    _amTyping = false;
    _store.setTyping(widget.chatId, false);
  }

  Future<void> _pickAndSendImage() async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (x != null) {
      await _runAction(() => _store.sendImageMessage(
          widget.chatId, File(x.path), widget.otherUid));
    }
  }

  Future<void> _sendLocation() async {
    await _runAction(() async {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw Exception('Location permission denied');
      }
      final pos = await Geolocator.getCurrentPosition();
      await _store.sendLocation(
          widget.chatId, _me.uid, pos.latitude, pos.longitude);
    });
  }

  Future<void> _openLocation(double lat, double lng) async {
    final url =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  // ---------- time helpers ----------
  String _bubbleTime(Timestamp? ts) =>
      ts == null ? '' : DateFormat('h:mm a').format(ts.toDate());

  String _dayLabel(Timestamp? ts) {
    if (ts == null) return '';
    final dt = ts.toDate();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    if (now.year == dt.year) return DateFormat('d MMMM').format(dt);
    return DateFormat('d MMM yyyy').format(dt);
  }

  bool _sameDay(Timestamp? a, Timestamp? b) {
    if (a == null || b == null) return false;
    final da = a.toDate();
    final db = b.toDate();
    return da.year == db.year && da.month == db.month && da.day == db.day;
  }

  void _onLongPress(String docId, Map<String, dynamic> m) {
    final type = (m['type'] ?? 'text').toString();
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
            const SizedBox(height: 8),
            if (type == 'text')
              ListTile(
                leading: const Icon(Iconsax.edit),
                title: const Text('Edit message'),
                onTap: () {
                  Navigator.pop(c);
                  _showEditDialog(docId, m['message'] ?? '');
                },
              ),
            ListTile(
              leading: const Icon(Iconsax.trash, color: Colors.red),
              title: const Text('Delete message',
                  style: TextStyle(color: Colors.red)),
              onTap: () {
                _store.deleteMessage(widget.chatId, docId);
                Navigator.pop(c);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(String docId, String oldText) {
    _editCtrl.text = oldText;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Edit Message'),
        content: TextField(controller: _editCtrl, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final t = _editCtrl.text.trim();
              if (t.isNotEmpty) {
                _store.editMessage(widget.chatId, docId, t);
              }
              Navigator.pop(c);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDF1F7),
      appBar: AppBar(
        backgroundColor: AppColors.darkBlue,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: StreamBuilder<AppUser?>(
          stream: _otherUserStream,
          builder: (context, snap) {
            final u = snap.data;
            final photo = u?.profilePictureUrl ?? '';
            final online = u?.isReallyOnline ?? false;
            final name =
                u != null ? FirestoreService.displayName(u.name) : _title;
            return GestureDetector(
              onTap: () => _showProfileSheet(context),
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white24,
                        backgroundImage: photo.isNotEmpty
                            ? CachedNetworkImageProvider(photo)
                            : null,
                        child: photo.isEmpty
                            ? const Icon(Iconsax.user,
                                size: 18, color: Colors.white)
                            : null,
                      ),
                      // green = online, grey = offline (always visible)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: online
                                ? AppColors.online
                                : Colors.grey.shade400,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: AppColors.darkBlue, width: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(
                            _otherTyping
                                ? 'typing...'
                                : online
                                    ? 'Online · tap for profile'
                                    : '${u?.lastSeenText ?? 'Offline'} · tap for profile',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11,
                                fontStyle: _otherTyping
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                                color: _otherTyping || online
                                    ? const Color(0xFF7EE0A3)
                                    : Colors.white60)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'block') _toggleBlock();
            },
            itemBuilder: (c) => [
              PopupMenuItem<String>(
                value: 'block',
                child: Row(
                  children: [
                    Icon(_iBlockedThem ? Icons.lock_open : Icons.block,
                        size: 18,
                        color: _iBlockedThem ? AppColors.accent : Colors.red),
                    const SizedBox(width: 10),
                    Text(_iBlockedThem ? 'Unblock user' : 'Block user'),
                  ],
                ),
              ),
            ],
          ),
        ],
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2))
            : null,
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _messagesStream,
                    builder: (context, snap) {
                      // Only show the spinner before the FIRST batch arrives.
                      // After that, keep showing the existing list while new
                      // snapshots stream in, so the screen never blanks out.
                      if (snap.connectionState == ConnectionState.waiting &&
                          !snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final msgs = snap.data?.docs ?? [];

                      if (msgs.length != _lastMarkedCount) {
                        _lastMarkedCount = msgs.length;
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          _store.markMessagesRead(widget.chatId);
                        });
                      }

                      if (msgs.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.accent.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Iconsax.message_text,
                                    size: 40, color: AppColors.accent),
                              ),
                              const SizedBox(height: 12),
                              const Text('Say hi 👋',
                                  style: TextStyle(
                                      color: AppColors.grey, fontSize: 15)),
                            ],
                          ),
                        );
                      }
                      return ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        itemCount: msgs.length,
                        itemBuilder: (context, i) {
                          final m = msgs[i].data() as Map<String, dynamic>;
                          final ts = m['timestamp'] as Timestamp?;
                          // List is reversed: msgs[i+1] is the OLDER message.
                          final olderTs = i + 1 < msgs.length
                              ? (msgs[i + 1].data()
                                      as Map<String, dynamic>)['timestamp']
                                  as Timestamp?
                              : null;
                          final showDay =
                              i == msgs.length - 1 || !_sameDay(ts, olderTs);
                          return Column(
                            children: [
                              if (showDay && ts != null) _dayChip(ts),
                              _bubble(msgs[i].id, m),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
                _iBlockedThem ? _blockedBanner() : _inputBar(),
              ],
            ),
    );
  }

  Widget _blockedBanner() => SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.block, color: Colors.red, size: 20),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'You blocked this user. Unblock to send messages.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.grey),
                ),
              ),
              TextButton(
                onPressed: _toggleBlock,
                child: const Text('Unblock'),
              ),
            ],
          ),
        ),
      );

  Widget _dayChip(Timestamp ts) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.darkBlue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            _dayLabel(ts),
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.darkBlue),
          ),
        ),
      );

  Widget _bubble(String docId, Map<String, dynamic> m) {
    final isMe = m['senderUid'] == _me.uid;
    final type = (m['type'] ?? 'text').toString();
    final isRead = m['isRead'] == true;
    final timeText = _bubbleTime(m['timestamp'] as Timestamp?);

    Widget content;
    if (type == 'image') {
      final imageUrl = (m['imageUrl'] ?? '').toString();
      final heroTag = 'chatimg_$docId';
      content = GestureDetector(
        onTap: () => PhotoViewScreen.open(context, imageUrl, heroTag: heroTag),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Hero(
            tag: heroTag,
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              width: 210,
              fit: BoxFit.cover,
              placeholder: (c, u) => Container(
                  width: 210, height: 210, color: Colors.grey.shade300),
              errorWidget: (c, u, e) => const Icon(Iconsax.gallery_slash),
            ),
          ),
        ),
      );
    } else if (type == 'location') {
      final lat = ((m['lat'] ?? 0) as num).toDouble();
      final lng = ((m['lng'] ?? 0) as num).toDouble();
      content = InkWell(
        onTap: () => _openLocation(lat, lng),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isMe
                    ? Colors.white.withValues(alpha: 0.2)
                    : AppColors.accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Iconsax.location,
                  size: 20, color: isMe ? Colors.white : AppColors.accent),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Live location',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isMe ? Colors.white : Colors.black87)),
                Text('Tap to open in Maps',
                    style: TextStyle(
                        fontSize: 11,
                        color: isMe ? Colors.white70 : AppColors.grey)),
              ],
            ),
          ],
        ),
      );
    } else {
      content = Text(
        '${m['message'] ?? ''}${(m['edited'] == true) ? '  (edited)' : ''}',
        style: TextStyle(
            color: isMe ? Colors.white : const Color(0xFF1A2433),
            fontSize: 15,
            height: 1.35),
      );
    }

    final bubble = Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      constraints:
          BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
      decoration: BoxDecoration(
        gradient: isMe
            ? const LinearGradient(
                colors: [Color(0xFF1E88E5), Color(0xFF1565C0)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight)
            : null,
        color: isMe ? null : Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isMe ? 18 : 4),
          bottomRight: Radius.circular(isMe ? 4 : 18),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          content,
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                timeText,
                style: TextStyle(
                    fontSize: 10,
                    color: isMe ? Colors.white70 : AppColors.grey),
              ),
              if (isMe) ...[
                const SizedBox(width: 4),
                Icon(
                  isRead ? Icons.done_all : Icons.done,
                  size: 14,
                  color: isRead ? const Color(0xFF8CE0FF) : Colors.white70,
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: isMe ? () => _onLongPress(docId, m) : null,
        child: bubble,
      ),
    );
  }

  Widget _inputBar() {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Iconsax.gallery, color: AppColors.grey),
              onPressed: _busy ? null : _pickAndSendImage,
            ),
            IconButton(
              icon: const Icon(Iconsax.location, color: AppColors.grey),
              onPressed: _busy ? null : _sendLocation,
            ),
            Expanded(
              child: TextField(
                controller: _msgCtrl,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Message...',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(left: 4),
              child: Material(
                color: _canSend ? AppColors.accent : Colors.grey.shade300,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _canSend ? _sendText : null,
                  child: const Padding(
                    padding: EdgeInsets.all(11),
                    child:
                        Icon(Icons.send_rounded, color: Colors.white, size: 22),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
