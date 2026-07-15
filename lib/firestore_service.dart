import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'app_user.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Same chat document no matter who starts the conversation.
  static String directChatId(String uidA, String uidB) {
    final ids = [uidA, uidB]..sort();
    return 'dm_${ids[0]}_${ids[1]}';
  }

  /// Display name rule: never show emails. Fallback to 'Student'.
  static String displayName(String? raw) {
    final s = (raw ?? '').trim();
    if (s.isEmpty || s.contains('@')) return 'Student';
    return s;
  }

  // ---------- USERS ----------
  Future<void> createUserIfMissing(AppUser user) async {
    final ref = _db.collection('users').doc(user.uid);
    if (!(await ref.get()).exists) await ref.set(user.toCreateMap());
  }

  /// Make sure the currently signed-in user has a profile document.
  /// Safe to call repeatedly. This fixes the case where a Google account
  /// reaches a screen before its Firestore doc finished being created,
  /// which otherwise left profile pages spinning forever.
  Future<void> ensureCurrentUserDoc() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    await createUserIfMissing(AppUser(
      uid: u.uid,
      email: u.email ?? '',
      name: u.displayName ?? '',
      profilePictureUrl: u.photoURL ?? '',
      phoneNumber: u.phoneNumber ?? '',
      isOnline: true,
    ));
  }

  Stream<AppUser?> userStream(String uid) {
    if (uid.trim().isEmpty) return Stream<AppUser?>.value(null);
    return _db
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((s) => s.exists ? AppUser.fromMap(s.data()!) : null);
  }

  Future<AppUser?> getUser(String uid) async {
    if (uid.trim().isEmpty) return null;
    final d = await _db.collection('users').doc(uid).get();
    return d.exists ? AppUser.fromMap(d.data()!) : null;
  }

  Future<void> updateUserRole(String uid,
      {bool? isDriver, bool? isProvider}) async {
    final data = <String, dynamic>{};
    if (isDriver != null) data['isDriver'] = isDriver;
    if (isProvider != null) data['isProvider'] = isProvider;
    await _db.collection('users').doc(uid).set(data, SetOptions(merge: true));
  }

  Future<void> updateProfile(String uid, Map<String, dynamic> data) =>
      _db.collection('users').doc(uid).set(data, SetOptions(merge: true));

  // ---------- PRIVACY ----------
  /// Persist both privacy toggles under users/{uid}.privacy.
  Future<void> updatePrivacySettings(
    String uid, {
    required bool profileVisible,
    required bool showOnline,
  }) =>
      _db.collection('users').doc(uid).set({
        'privacy': {
          'profileVisible': profileVisible,
          'showOnline': showOnline,
        }
      }, SetOptions(merge: true));

  /// Read the privacy toggles. Defaults to visible + online when unset.
  Future<({bool profileVisible, bool showOnline})> getPrivacySettings(
      String uid) async {
    if (uid.trim().isEmpty) return (profileVisible: true, showOnline: true);
    final doc = await _db.collection('users').doc(uid).get();
    final privacy = Map<String, dynamic>.from(doc.data()?['privacy'] ?? {});
    return (
      profileVisible: (privacy['profileVisible'] ?? true) as bool,
      showOnline: (privacy['showOnline'] ?? true) as bool,
    );
  }

  // ---------- STORAGE ----------
  Future<String> uploadImage(File file, String path) async {
    final ref = FirebaseStorage.instance.ref(path);
    await ref.putFile(file, SettableMetadata(contentType: 'image/jpeg'));
    return ref.getDownloadURL();
  }

  Future<void> deleteImageIfExists(String path) async {
    try {
      await FirebaseStorage.instance.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }

  // ---------- MARKETPLACE ----------
  Future<void> addProduct(
      String title, String price, String category, String description,
      {String imageUrl = '', List<String> imageUrls = const []}) async {
    final user = FirebaseAuth.instance.currentUser!;
    final me = await getUser(user.uid);
    // imageUrl (first photo) is kept for grid cards & older readers;
    // imageUrls holds the full gallery.
    await _db.collection('products').add({
      'title': title,
      'price': price,
      'category': category,
      'description': description,
      'imageUrl': imageUrl,
      'imageUrls': imageUrls,
      'sellerUid': user.uid,
      'sellerName': displayName(me?.name),
      'sold': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getProducts() => _db
      .collection('products')
      .orderBy('createdAt', descending: true)
      .snapshots();

  /// My own listings (sorted client-side to avoid a composite index).
  Stream<QuerySnapshot> getMyProducts(String uid) => _db
      .collection('products')
      .where('sellerUid', isEqualTo: uid)
      .snapshots();

  Future<void> deleteProduct(String id) =>
      _db.collection('products').doc(id).delete();

  /// Mark a listing as sold (or available again).
  Future<void> markProductSold(String id, bool sold) =>
      _db.collection('products').doc(id).update({'sold': sold});

  // ---------- SAVED PRODUCTS (bookmarks) ----------
  /// Bookmark / un-bookmark a product. Stored as a `savedProducts` array on
  /// the current user's document (same pattern as `favorites`).
  Future<void> toggleSavedProduct(String productId, bool save) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    await _db.collection('users').doc(me).set({
      'savedProducts': save
          ? FieldValue.arrayUnion([productId])
          : FieldValue.arrayRemove([productId]),
    }, SetOptions(merge: true));
  }

  /// Live single product (used by the Saved Items list to reflect price /
  /// SOLD changes and to detect deletion).
  Stream<DocumentSnapshot> productStream(String id) =>
      _db.collection('products').doc(id).snapshots();

  // ---------- SERVICES ----------
  Future<void> addService(String title, String description) async {
    final user = FirebaseAuth.instance.currentUser!;
    final me = await getUser(user.uid);
    await _db.collection('services').add({
      'title': title,
      'description': description,
      'providerUid': user.uid,
      'providerName': displayName(me?.name),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getServices() => _db
      .collection('services')
      .orderBy('createdAt', descending: true)
      .snapshots();

  Stream<QuerySnapshot> getMyServices(String uid) => _db
      .collection('services')
      .where('providerUid', isEqualTo: uid)
      .snapshots();

  Future<void> deleteService(String id) =>
      _db.collection('services').doc(id).delete();

  // ---------- REVIEWS ----------
  /// One review per (target, reviewer) pair. Submitting again updates the
  /// old review and recalculates the target's average rating atomically.
  Future<void> submitReview({
    required String targetUid,
    required double rating,
    required String comment,
  }) async {
    final me = FirebaseAuth.instance.currentUser!;
    if (me.uid == targetUid) {
      throw Exception("You can't rate yourself");
    }
    final myDoc = await getUser(me.uid);
    final reviewerName = displayName(myDoc?.name);

    final reviewRef = _db.collection('reviews').doc('${targetUid}_${me.uid}');
    final userRef = _db.collection('users').doc(targetUid);

    await _db.runTransaction((tx) async {
      final prev = await tx.get(reviewRef);
      final userSnap = await tx.get(userRef);
      final data = userSnap.data() ?? {};

      int count = ((data['totalRatings'] ?? 0) as num).toInt();
      double total = ((data['rating'] ?? 0) as num).toDouble() * count;

      if (prev.exists) {
        total -= ((prev.data()!['rating'] ?? 0) as num).toDouble();
      } else {
        count += 1;
      }
      total += rating;
      final newAvg = count == 0 ? 0.0 : total / count;

      tx.set(reviewRef, {
        'reviewerId': me.uid,
        'reviewerName': reviewerName,
        'targetUid': targetUid,
        'rating': rating,
        'comment': comment,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(userRef, {'rating': newAvg, 'totalRatings': count},
          SetOptions(merge: true));
    });
  }

  /// All reviews received by a user (sorted client-side by date).
  Stream<QuerySnapshot> reviewsFor(String targetUid) => _db
      .collection('reviews')
      .where('targetUid', isEqualTo: targetUid)
      .snapshots();

  // ---------- CHAT ----------
  Future<void> ensureChat({
    required String chatId,
    required String otherUid,
    required String otherName,
  }) async {
    final me = FirebaseAuth.instance.currentUser!;
    if (otherUid.trim().isEmpty) throw Exception('Recipient id is missing');

    final myDoc = await getUser(me.uid);
    final otherDoc = await getUser(otherUid);
    final myName = displayName(myDoc?.name);
    final theirName =
        otherDoc != null ? displayName(otherDoc.name) : displayName(otherName);

    await _db.collection('chats').doc(chatId).set({
      'participants': FieldValue.arrayUnion([me.uid, otherUid]),
      'participantNames': {me.uid: myName, otherUid: theirName},
      'unreadCount': {me.uid: 0},
    }, SetOptions(merge: true));
  }

  Future<void> sendMessage(String chatId, String text, String otherUid) async {
    final me = FirebaseAuth.instance.currentUser!;
    final ref = _db.collection('chats').doc(chatId);
    await ref.collection('messages').add({
      'senderUid': me.uid,
      'message': text,
      'type': 'text',
      'isRead': false,
      'edited': false,
      'timestamp': FieldValue.serverTimestamp(),
    });
    await ref.set({
      'lastMessage': text,
      'lastMessageTime': FieldValue.serverTimestamp(),
      if (otherUid.isNotEmpty)
        'unreadCount': {otherUid: FieldValue.increment(1)},
    }, SetOptions(merge: true));
  }

  Future<void> sendImageMessage(
      String chatId, File file, String otherUid) async {
    final me = FirebaseAuth.instance.currentUser!;
    final url = await uploadImage(file,
        'chat_images/${chatId}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    final ref = _db.collection('chats').doc(chatId);
    await ref.collection('messages').add({
      'senderUid': me.uid,
      'type': 'image',
      'imageUrl': url,
      'message': '',
      'isRead': false,
      'timestamp': FieldValue.serverTimestamp(),
    });
    await ref.set({
      'lastMessage': '📷 Photo',
      'lastMessageTime': FieldValue.serverTimestamp(),
      if (otherUid.isNotEmpty)
        'unreadCount': {otherUid: FieldValue.increment(1)},
    }, SetOptions(merge: true));
  }

  Future<void> sendLocation(
      String chatId, String senderUid, double lat, double lng) async {
    final ref = _db.collection('chats').doc(chatId);
    await ref.collection('messages').add({
      'senderUid': senderUid,
      'type': 'location',
      'lat': lat,
      'lng': lng,
      'message': '',
      'isRead': false,
      'timestamp': FieldValue.serverTimestamp(),
    });
    await ref.set({
      'lastMessage': '📍 Location',
      'lastMessageTime': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Typing indicator: writes my typing status into the chat doc.
  Future<void> setTyping(String chatId, bool typing) async {
    final me = FirebaseAuth.instance.currentUser;
    if (me == null) return;
    try {
      await _db.collection('chats').doc(chatId).set({
        'typing': {me.uid: typing},
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Mark all messages from the other person as read.
  Future<void> markMessagesRead(String chatId) async {
    final me = FirebaseAuth.instance.currentUser;
    if (me == null) return;
    final ref = _db.collection('chats').doc(chatId);
    final q = await ref
        .collection('messages')
        .where('isRead', isEqualTo: false)
        .get();
    final batch = _db.batch();
    var changed = false;
    for (final d in q.docs) {
      if (d.data()['senderUid'] != me.uid) {
        batch.update(d.reference, {'isRead': true});
        changed = true;
      }
    }
    if (changed) await batch.commit();
    await ref.set({
      'unreadCount': {me.uid: 0}
    }, SetOptions(merge: true));
  }

  /// Reset my unread counter to 0 across every conversation at once.
  Future<void> markAllChatsRead() async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;
    final chats = await _db
        .collection('chats')
        .where('participants', arrayContains: me)
        .get();
    if (chats.docs.isEmpty) return;
    final batch = _db.batch();
    for (final d in chats.docs) {
      batch.set(
          d.reference,
          {
            'unreadCount': {me: 0}
          },
          SetOptions(merge: true));
    }
    await batch.commit();
  }

  /// Delete an entire conversation (all messages, then the chat itself).
  Future<void> deleteChat(String chatId) async {
    final ref = _db.collection('chats').doc(chatId);
    while (true) {
      final snap = await ref.collection('messages').limit(200).get();
      if (snap.docs.isEmpty) break;
      final batch = _db.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
    await ref.delete();
  }

  Future<void> editMessage(String chatId, String docId, String newText) => _db
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .doc(docId)
          .update({
        'message': newText,
        'edited': true,
      });

  Future<void> deleteMessage(String chatId, String docId) => _db
      .collection('chats')
      .doc(chatId)
      .collection('messages')
      .doc(docId)
      .delete();

  Stream<QuerySnapshot> getMessages(String chatId) => _db
      .collection('chats')
      .doc(chatId)
      .collection('messages')
      .orderBy('timestamp', descending: true)
      .snapshots();

  Stream<QuerySnapshot> myChats(String uid) => _db
      .collection('chats')
      .where('participants', arrayContains: uid)
      .snapshots();

  // ---------- FAVORITES & REPORTS ----------
  Future<void> toggleFavorite(String providerUid, bool add) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    await _db.collection('users').doc(me).set({
      'favorites': add
          ? FieldValue.arrayUnion([providerUid])
          : FieldValue.arrayRemove([providerUid]),
    }, SetOptions(merge: true));
  }

  // ---------- BLOCK / UNBLOCK ----------
  /// Block or unblock another user. Stored as a `blockedUsers` array on the
  /// current user's document. Blocked conversations are hidden from the chat
  /// list and message sending to them is disabled.
  Future<void> toggleBlockUser(String otherUid, bool block) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    await _db.collection('users').doc(me).set({
      'blockedUsers': block
          ? FieldValue.arrayUnion([otherUid])
          : FieldValue.arrayRemove([otherUid]),
    }, SetOptions(merge: true));
  }

  /// Live set of UIDs the current user has blocked.
  Stream<Set<String>> myBlockedUsers() {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return Stream<Set<String>>.value({});
    return _db.collection('users').doc(me).snapshots().map((d) =>
        Set<String>.from((d.data() ?? const {})['blockedUsers'] ?? const []));
  }

  // ---------- ACCOUNT DELETION ----------
  Future<void> _deleteByQuery(
      String collection, String field, String uid) async {
    final snap =
        await _db.collection(collection).where(field, isEqualTo: uid).get();
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = _db.batch();
      for (final d in snap.docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }

  /// Remove EVERYTHING this user owns: marketplace listings, services,
  /// lost & found posts, events, the reviews they wrote, every conversation
  /// they're part of (and its messages), and finally the profile document
  /// itself — which also clears their phone number and FCM token.
  /// Call this BEFORE deleting the Firebase Auth account (while the user still
  /// has write permission).
  Future<void> purgeUserData(String uid) async {
    await _deleteByQuery('products', 'sellerUid', uid);
    await _deleteByQuery('services', 'providerUid', uid);
    await _deleteByQuery('lost_found', 'contactUid', uid);
    await _deleteByQuery('events', 'organizerUid', uid);
    await _deleteByQuery('reviews', 'reviewerId', uid);

    // Conversations the user is part of, including their messages.
    final chats = await _db
        .collection('chats')
        .where('participants', arrayContains: uid)
        .get();
    for (final c in chats.docs) {
      while (true) {
        final msgs =
            await c.reference.collection('messages').limit(300).get();
        if (msgs.docs.isEmpty) break;
        final batch = _db.batch();
        for (final m in msgs.docs) {
          batch.delete(m.reference);
        }
        await batch.commit();
      }
      await c.reference.delete();
    }

    // Profile doc: phone number, FCM token, favorites, saved items, privacy.
    await _db.collection('users').doc(uid).delete();
  }

  Future<void> reportUser(String targetUid, String reason) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    await _db.collection('reports').add({
      'reporterUid': me,
      'targetUid': targetUid,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------- LOST & FOUND ----------
  /// type is 'lost' or 'found'.
  Future<void> addLostFound({
    required String type,
    required String title,
    required String description,
    required String location,
    String imageUrl = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser!;
    final me = await getUser(user.uid);
    await _db.collection('lost_found').add({
      'type': type,
      'title': title,
      'description': description,
      'location': location,
      'imageUrl': imageUrl,
      'contactUid': user.uid,
      'contactName': displayName(me?.name),
      'resolved': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getLostFound() => _db
      .collection('lost_found')
      .orderBy('createdAt', descending: true)
      .snapshots();

  Future<void> markLostFoundResolved(String id, bool resolved) =>
      _db.collection('lost_found').doc(id).update({'resolved': resolved});

  Future<void> deleteLostFound(String id) =>
      _db.collection('lost_found').doc(id).delete();

  // ---------- CAMPUS EVENTS ----------
  Future<void> addEvent({
    required String title,
    required String description,
    required String location,
    required DateTime date,
    String imageUrl = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser!;
    final me = await getUser(user.uid);
    await _db.collection('events').add({
      'title': title,
      'description': description,
      'location': location,
      'date': Timestamp.fromDate(date),
      'imageUrl': imageUrl,
      'organizerUid': user.uid,
      'organizerName': displayName(me?.name),
      'interestedUsers': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getEvents() =>
      _db.collection('events').orderBy('date', descending: false).snapshots();

  Future<void> toggleEventInterest(String id, bool interested) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    await _db.collection('events').doc(id).update({
      'interestedUsers': interested
          ? FieldValue.arrayUnion([me])
          : FieldValue.arrayRemove([me]),
    });
  }

  Future<void> deleteEvent(String id) =>
      _db.collection('events').doc(id).delete();
}
