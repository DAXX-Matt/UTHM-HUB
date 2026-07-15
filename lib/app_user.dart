import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String uid;
  final String email;
  final String name;
  final String phoneNumber;
  final String faculty;
  final String yearOfStudy;
  final String bio;
  final String profilePictureUrl;
  final String role;
  final bool isOnline;
  final bool isDriver;
  final bool isProvider;
  final double rating;
  final int totalRatings;
  final Timestamp? lastSeen;

  // ---------- PRIVACY (stored under users/{uid}.privacy) ----------
  /// When false, other users cannot open this person's profile.
  final bool profileVisible;

  /// When false, this person always appears offline to everyone else.
  final bool showOnline;

  AppUser({
    required this.uid,
    required this.email,
    this.name = '',
    this.phoneNumber = '',
    this.faculty = '',
    this.yearOfStudy = '',
    this.bio = '',
    this.profilePictureUrl = '',
    this.role = 'student',
    this.isOnline = false,
    this.isDriver = false,
    this.isProvider = false,
    this.rating = 0,
    this.totalRatings = 0,
    this.lastSeen,
    this.profileVisible = true,
    this.showOnline = true,
  });

  /// TRUE online: flag is set AND the heartbeat is fresh (< 5 minutes).
  /// Protects against users who closed the app without logging out.
  /// Also respects the "Show my online status" privacy toggle: when the
  /// user turned it off, they always read as offline.
  bool get isReallyOnline {
    if (!showOnline) return false;
    if (!isOnline) return false;
    final ls = lastSeen;
    if (ls == null) return false;
    return DateTime.now().difference(ls.toDate()).inMinutes < 5;
  }

  /// Friendly "last seen" label for offline users.
  String get lastSeenText {
    final ls = lastSeen;
    if (ls == null) return 'Offline';
    final diff = DateTime.now().difference(ls.toDate());
    if (diff.inMinutes < 1) return 'Last seen just now';
    if (diff.inMinutes < 60) return 'Last seen ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Last seen ${diff.inHours}h ago';
    final dt = ls.toDate();
    return 'Last seen ${dt.day}/${dt.month}/${dt.year}';
  }

  Map<String, dynamic> toCreateMap() => {
        'uid': uid,
        'email': email,
        'name': name,
        'phoneNumber': phoneNumber,
        'faculty': faculty,
        'yearOfStudy': yearOfStudy,
        'bio': bio,
        'profilePictureUrl': profilePictureUrl,
        'role': role,
        'isOnline': isOnline,
        'isDriver': isDriver,
        'isProvider': isProvider,
        'rating': rating,
        'totalRatings': totalRatings,
        'createdAt': FieldValue.serverTimestamp(),
        'lastSeen': FieldValue.serverTimestamp(),
      };

  factory AppUser.fromMap(Map<String, dynamic> m) {
    final privacy = Map<String, dynamic>.from(m['privacy'] ?? {});
    return AppUser(
      uid: m['uid'] ?? '',
      email: m['email'] ?? '',
      name: m['name'] ?? '',
      phoneNumber: m['phoneNumber'] ?? '',
      faculty: m['faculty'] ?? '',
      yearOfStudy: m['yearOfStudy'] ?? '',
      bio: m['bio'] ?? '',
      profilePictureUrl: m['profilePictureUrl'] ?? '',
      role: m['role'] ?? 'student',
      isOnline: m['isOnline'] ?? false,
      isDriver: m['isDriver'] ?? false,
      isProvider: m['isProvider'] ?? false,
      rating: (m['rating'] ?? 0).toDouble(),
      totalRatings: (m['totalRatings'] ?? 0) as int,
      lastSeen: m['lastSeen'] as Timestamp?,
      profileVisible: privacy['profileVisible'] ?? true,
      showOnline: privacy['showOnline'] ?? true,
    );
  }
}
