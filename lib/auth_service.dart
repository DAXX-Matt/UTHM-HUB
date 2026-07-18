import 'package:flutter/services.dart' show PlatformException;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'cloud_functions.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _store = FirestoreService();

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Normalize a Malaysian phone number to +60 format.
  static String normalizeMalaysianPhone(String input) {
    var raw = input.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (raw.isEmpty) throw AuthException('Please enter your phone number');
    if (raw.startsWith('+60')) raw = raw.substring(3);
    if (raw.startsWith('60')) raw = raw.substring(2);
    if (raw.startsWith('0')) raw = raw.substring(1);
    raw = '+60$raw';
    if (raw.length < 11) {
      throw AuthException('Please enter a valid Malaysian number');
    }
    return raw;
  }

  // ---------- EMAIL ----------
  Future<void> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);
      await _store.createUserIfMissing(AppUser(
        uid: cred.user!.uid,
        email: cred.user!.email ?? email.trim(),
        name: name,
        isOnline: true,
      ));
      // Email/password accounts start UNVERIFIED -> send the link now so the
      // user can confirm their address. Non-fatal if it fails.
      try {
        await cred.user!.sendEmailVerification();
      } catch (_) {}
    } on FirebaseAuthException catch (e) {
      throw AuthException(_authMsg(e));
    } on FirebaseException catch (e) {
      throw AuthException(_dbMsg(e));
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
          email: email.trim(), password: password);
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .set({'isOnline': true}, SetOptions(merge: true));
      } catch (_) {}
    } on FirebaseAuthException catch (e) {
      throw AuthException(_authMsg(e));
    } on FirebaseException catch (e) {
      throw AuthException(_dbMsg(e));
    }
  }

  Future<void> signInWithGoogle() async {
    try {
      // Ensure a clean account picker every time (avoids stale-token failures).
      await GoogleSignIn().signOut();
      final gUser = await GoogleSignIn().signIn();
      if (gUser == null) throw AuthException('Google sign-in cancelled');
      final gAuth = await gUser.authentication;
      if (gAuth.idToken == null) {
        // No idToken almost always means the Android OAuth client / SHA-1
        // fingerprint is missing in Firebase for this build.
        throw AuthException(
            'Google sign-in is not configured for this app build. '
            'Add this device\'s SHA-1 & SHA-256 fingerprints in Firebase '
            'Console and re-download google-services.json.');
      }
      final credential = GoogleAuthProvider.credential(
          accessToken: gAuth.accessToken, idToken: gAuth.idToken);
      final cred = await _auth.signInWithCredential(credential);
      try {
        await _store.createUserIfMissing(AppUser(
          uid: cred.user!.uid,
          email: cred.user!.email ?? '',
          name: cred.user!.displayName ?? '',
          profilePictureUrl: cred.user!.photoURL ?? '',
          isOnline: true,
        ));
      } catch (_) {}
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_authMsg(e));
    } on FirebaseException catch (e) {
      throw AuthException(_dbMsg(e));
    } on PlatformException catch (e) {
      // ApiException 10 = DEVELOPER_ERROR: the signing certificate (SHA-1)
      // used by this build is not registered as an Android OAuth client in
      // Firebase. This is the usual cause of "something went wrong".
      if (e.code == 'sign_in_failed' && (e.message ?? '').contains('10')) {
        throw AuthException(
            'Google sign-in failed (config error 10). The SHA-1 fingerprint '
            'of this build is not registered in Firebase. Add the SHA-1 & '
            'SHA-256 keys in Firebase Console > Project Settings, then '
            're-download google-services.json.');
      }
      throw AuthException('Google sign-in failed: ${e.message ?? e.code}');
    }
  }

  // ---------- PHONE (OTP) ----------
  Future<void> verifyPhone({
    required String phoneNumber,
    required void Function(String verificationId) codeSent,
    required void Function(FirebaseAuthException e) onError,
    void Function(PhoneAuthCredential credential)? onAutoVerified,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) {
        if (onAutoVerified != null) onAutoVerified(credential);
      },
      verificationFailed: onError,
      codeSent: (verificationId, resendToken) => codeSent(verificationId),
      codeAutoRetrievalTimeout: (verificationId) {},
    );
  }

  /// Sign in with a phone credential.
  /// A number is considered "registered" if the signed-in user already has
  /// a profile document in Firestore. This is more reliable than the
  /// isNewUser flag (which misbehaves with Firebase test phone numbers).
  Future<UserCredential> signInWithPhoneAuthCredential(
    PhoneAuthCredential credential, {
    bool allowNewUser = false,
  }) async {
    final cred = await _auth.signInWithCredential(credential);
    final user = cred.user!;
    final isNew = cred.additionalUserInfo?.isNewUser ?? false;

    // The real test: does this account have a profile in our database?
    final existingProfile = await _store.getUser(user.uid);

    if (existingProfile == null && !allowNewUser) {
      // No profile -> this phone number belongs to no registered account.
      if (isNew) {
        try {
          await user.delete();
        } catch (_) {}
      }
      try {
        await _auth.signOut();
      } catch (_) {}
      throw AuthException(
          'This phone number is not registered. Please sign up with '
          'Email or Google first, then link your phone in Settings.');
    }

    // Status/profile writes are NON-FATAL: a denied write must never
    // break a successful login. Presence heartbeat will retry anyway.
    try {
      await _store.createUserIfMissing(AppUser(
        uid: user.uid,
        email: user.email ?? '',
        name: user.displayName ?? '',
        phoneNumber: user.phoneNumber ?? '',
        isOnline: true,
      ));
    } catch (_) {}
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'isOnline': true}, SetOptions(merge: true));
    } catch (_) {}
    return cred;
  }

  Future<UserCredential> signInWithSmsCode({
    required String verificationId,
    required String smsCode,
    bool allowNewUser = false,
  }) {
    final credential = PhoneAuthProvider.credential(
        verificationId: verificationId, smsCode: smsCode);
    return signInWithPhoneAuthCredential(credential,
        allowNewUser: allowNewUser);
  }

  String phoneError(FirebaseAuthException e) {
    final msg = (e.message ?? '').toLowerCase();
    if (e.code == 'operation-not-allowed' ||
        e.code == 'billing-not-enabled' ||
        msg.contains('region') ||
        msg.contains('not allowed')) {
      return 'Phone login is not enabled yet. Please use Email or Google login instead.';
    }
    switch (e.code) {
      case 'invalid-phone-number':
        return 'Invalid phone number';
      case 'too-many-requests':
        return 'Too many attempts. Try again later';
      case 'invalid-verification-code':
        return 'Wrong OTP code';
      case 'session-expired':
        return 'Code expired. Request a new one';
      case 'missing-client-identifier':
        return 'Setup error: add SHA-1 & SHA-256 in Firebase Console';
      case 'credential-already-in-use':
        return 'This phone number is already linked to another account';
      case 'provider-already-linked':
        return 'A phone number is already linked to this account';
      default:
        return e.message ?? 'Phone verification failed';
    }
  }

  /// Reload the user from the server and return the fresh verified status.
  /// Needed because emailVerified is cached locally until reload().
  Future<bool> reloadEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    return _auth.currentUser?.emailVerified ?? false;
  }

  // Returns sign-in provider ids, e.g. ['password'], ['google.com'], ['phone']
  List<String> getCurrentUserProvider() {
    final u = _auth.currentUser;
    return u?.providerData.map((p) => p.providerId).toList() ?? [];
  }

  // Link a phone number to the currently logged-in account
  Future<void> linkPhone(String verificationId, String smsCode) async {
    final user = _auth.currentUser;
    if (user == null) throw AuthException('Not logged in');
    final credential = PhoneAuthProvider.credential(
        verificationId: verificationId, smsCode: smsCode);
    await user.linkWithCredential(credential);
    await user.reload();
    final phone = _auth.currentUser?.phoneNumber ?? '';
    await _store.updateProfile(user.uid, {'phoneNumber': phone});
  }

  /// Replace the phone number already linked to this account with a new one.
  /// Verifies the new number by OTP first, then updates Auth + Firestore.
  Future<void> updatePhoneNumber(String verificationId, String smsCode) async {
    final user = _auth.currentUser;
    if (user == null) throw AuthException('Not logged in');
    final credential = PhoneAuthProvider.credential(
        verificationId: verificationId, smsCode: smsCode);
    try {
      await user.updatePhoneNumber(credential);
      await user.reload();
      final phone = _auth.currentUser?.phoneNumber ?? '';
      await _store.updateProfile(user.uid, {'phoneNumber': phone});
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw AuthException(
            'For security, please log out and log in again before '
            'changing your phone number.');
      }
      throw AuthException(_authMsg(e));
    }
  }

  /// Unlink (remove) the phone number from this account.
  Future<void> unlinkPhone() async {
    final user = _auth.currentUser;
    if (user == null) throw AuthException('Not logged in');
    final hasPassword =
        user.providerData.any((p) => p.providerId == 'password');
    final hasGoogle =
        user.providerData.any((p) => p.providerId == 'google.com');
    if (!hasPassword && !hasGoogle) {
      // Phone is the only way they can sign in -> don't strand them.
      throw AuthException(
          'Phone is your only sign-in method, so it can\'t be removed. '
          'Add an email/password or Google login first.');
    }
    try {
      await user.unlink('phone');
      await user.reload();
      await _store.updateProfile(user.uid, {'phoneNumber': ''});
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw AuthException(
            'For security, please log out and log in again before '
            'removing your phone number.');
      }
      throw AuthException(_authMsg(e));
    }
  }

  // ---------- COMMON ----------
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_authMsg(e));
    }
  }

  /// Update the password of the CURRENTLY signed-in user.
  /// Used after phone-OTP re-authentication (forgot password via phone).
  Future<void> updatePassword(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw AuthException('Session expired. Please verify your phone again.');
    }
    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw AuthException('Session too old. Please verify your phone again.');
      }
      throw AuthException(_authMsg(e));
    }
  }

  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .set({'isOnline': false}, SetOptions(merge: true));
      } catch (_) {}
    }
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  String _authMsg(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Invalid email format';
      case 'user-not-found':
        return 'Account not found';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password';
      case 'email-already-in-use':
        return 'This email is already registered';
      case 'weak-password':
        return 'Password too weak (min. 6 characters)';
      case 'network-request-failed':
        return 'No internet connection';
      case 'too-many-requests':
        return 'Too many attempts. Try again later';
      default:
        return e.message ?? 'Authentication error';
    }
  }

  String _dbMsg(FirebaseException e) {
    if (e.code == 'permission-denied') {
      return 'Access denied. Make sure Firestore rules are published.';
    }
    return e.message ?? 'Database error';
  }

  // Ask the server to generate a code and email it. The code itself,
  // the EmailJS keys, and the rate limiting all live in the Cloud
  // Function — none of it is in the app.
  Future<void> requestPasswordOtp(String email) async {
    late final http.Response res;
    try {
      res = await http.post(
        Uri.parse(CloudFunctions.sendPasswordOtp),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': email.trim()}),
      );
    } catch (_) {
      throw AuthException('Network error. Check your connection and try again.');
    }
    if (res.statusCode == 200) return;
    throw AuthException(_functionError(res, 'Could not send the code.'));
  }

  // Check a code without consuming it, so the UI can move on to the
  // new-password screen. The server re-checks it again on reset.
  Future<bool> verifyPasswordOtp(String email, String code) async {
    late final http.Response res;
    try {
      res = await http.post(
        Uri.parse(CloudFunctions.verifyPasswordOtp),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': email.trim(), 'otp': code.trim()}),
      );
    } catch (_) {
      throw AuthException('Network error. Check your connection and try again.');
    }
    if (res.statusCode == 200) return true;
    if (res.statusCode == 400 || res.statusCode == 429) return false;
    throw AuthException(_functionError(res, 'Could not verify the code.'));
  }

  // Pull a human-readable message out of a Cloud Function response.
  String _functionError(http.Response res, String fallback) {
    try {
      final body = json.decode(res.body) as Map<String, dynamic>;
      final msg = body['error'];
      if (msg is String && msg.isNotEmpty) return msg;
    } catch (_) {}
    return fallback;
  }
}
