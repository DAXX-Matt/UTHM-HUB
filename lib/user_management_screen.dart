import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:iconsax/iconsax.dart';
import 'firestore_service.dart';
import 'auth_service.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});
  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final _store = FirestoreService();
  final _auth = FirebaseAuth.instance;
  List<String> _providers = [];
  bool _profileVisible = true;
  bool _showOnline = true;
  bool _loadingPrivacy = true;

  bool get _isEmailUser => _providers.contains('password');
  bool get _isGoogleUser => _providers.contains('google.com');

  bool _emailVerified = false;

  @override
  void initState() {
    super.initState();
    _providers =
        _auth.currentUser?.providerData.map((p) => p.providerId).toList() ?? [];
    _emailVerified = _auth.currentUser?.emailVerified ?? false;
    _loadPrivacy();
    _refreshVerified();
  }

  Future<void> _refreshVerified() async {
    try {
      final v = await AuthService().reloadEmailVerified();
      if (mounted) setState(() => _emailVerified = v);
    } catch (_) {}
  }

  Future<void> _loadPrivacy() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _loadingPrivacy = false);
      return;
    }
    try {
      final p = await _store.getPrivacySettings(uid);
      _profileVisible = p.profileVisible;
      _showOnline = p.showOnline;
    } catch (_) {}
    if (mounted) setState(() => _loadingPrivacy = false);
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _sendVerification() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.sendEmailVerification();
      _snack('Verification email sent. Check your inbox, then reopen the app.');
    } catch (e) {
      _snack('Could not send verification email: $e');
    }
  }

  /// Persist the toggles. On failure, revert the switch and tell the user
  /// so the UI never claims a setting was saved when it wasn't.
  Future<void> _savePrivacy({required VoidCallback revert}) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _store.updatePrivacySettings(
        uid,
        profileVisible: _profileVisible,
        showOnline: _showOnline,
      );
    } catch (e) {
      if (mounted) {
        setState(revert);
        _snack('Could not save privacy setting. Please try again.');
      }
    }
  }

  // ---------- CHANGE PASSWORD (email/password users only) ----------
  Future<void> _changePassword() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final email = user.email ?? '';
    final current = TextEditingController();
    final newPass = TextEditingController();
    final confirm = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: current,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Current password')),
            const SizedBox(height: 8),
            TextField(
                controller: newPass,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password')),
            const SizedBox(height: 8),
            TextField(
                controller: confirm,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Confirm new password')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Update')),
        ],
      ),
    );

    if (ok != true) return;
    if (newPass.text.length < 6) {
      _snack('New password must be at least 6 characters.');
      return;
    }
    if (newPass.text != confirm.text) {
      _snack('New passwords do not match.');
      return;
    }
    try {
      final cred =
          EmailAuthProvider.credential(email: email, password: current.text);
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPass.text);
      _snack('Password updated successfully.');
    } on FirebaseAuthException catch (e) {
      _snack(e.code == 'wrong-password' || e.code == 'invalid-credential'
          ? 'Current password is incorrect.'
          : (e.message ?? 'Failed to update password.'));
    }
  }

  // ---------- DELETE ACCOUNT (all users) ----------
  Future<void> _deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) {
      _snack('You are not logged in.');
      return;
    }
    final email = user.email ?? '';
    final pass = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'This permanently deletes your account and data. This cannot be undone.'),
            if (_isEmailUser) ...[
              const SizedBox(height: 12),
              TextField(
                  controller: pass,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Enter your password to confirm')),
            ],
            if (_isGoogleUser) ...[
              const SizedBox(height: 12),
              const Text(
                  'You will be asked to pick your Google account again to confirm.',
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ],
        ),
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
      // ---- Re-authenticate based on provider (required before delete) ----
      if (_isGoogleUser) {
        final gUser = await GoogleSignIn().signIn();
        if (gUser == null) {
          _snack('Re-authentication cancelled.');
          return;
        }
        final gAuth = await gUser.authentication;
        final cred = GoogleAuthProvider.credential(
            accessToken: gAuth.accessToken, idToken: gAuth.idToken);
        await user.reauthenticateWithCredential(cred);
      } else if (_isEmailUser && email.isNotEmpty) {
        final cred =
            EmailAuthProvider.credential(email: email, password: pass.text);
        await user.reauthenticateWithCredential(cred);
      }

      // ---- Delete ALL Firestore data this user owns ----
      // (listings, services, lost & found, events, reviews, chats + messages,
      //  and the profile doc which clears their phone number & FCM token).
      final uid = user.uid;
      await _store.purgeUserData(uid);
      try {
        await FirebaseStorage.instance.ref('avatars/$uid.jpg').delete();
      } catch (_) {}

      await user.delete(); // AuthGate returns to Welcome
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        _snack('Please log out and log in again, then delete your account.');
      } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        _snack('Password is incorrect.');
      } else {
        _snack(e.message ?? 'Failed to delete account.');
      }
    } catch (e) {
      _snack('Failed to delete account: $e');
    }
  }

  String _fmt(DateTime? d) =>
      d == null ? '-' : d.toLocal().toString().split('.').first;

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final hasEmail = (user?.email ?? '').isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('User Management')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (hasEmail)
            Card(
              child: ListTile(
                leading: Icon(
                    _emailVerified
                        ? Icons.verified
                        : Icons.mark_email_unread_outlined,
                    color: _emailVerified ? Colors.green : Colors.orange),
                title: Text(
                    _emailVerified ? 'Email verified' : 'Email not verified'),
                subtitle: Text(_emailVerified
                    ? (user?.email ?? '')
                    : 'We\'ll email you a link. Tap it, then come back and refresh.'),
                trailing: _emailVerified
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'I\'ve verified — refresh',
                            icon: const Icon(Iconsax.refresh, size: 18),
                            onPressed: () async {
                              await _refreshVerified();
                              if (mounted) {
                                _snack(_emailVerified
                                    ? 'Email verified!'
                                    : 'Still not verified yet.');
                              }
                            },
                          ),
                          TextButton(
                              onPressed: _sendVerification,
                              child: const Text('Send link')),
                        ],
                      ),
              ),
            ),
          if (_isEmailUser)
            Card(
              child: ListTile(
                leading: const Icon(Iconsax.lock),
                title: const Text('Change Password'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: _changePassword,
              ),
            )
          else
            Card(
              child: ListTile(
                leading: const Icon(Iconsax.info_circle),
                title: const Text('Password'),
                subtitle: Text(_isGoogleUser
                    ? 'You logged in with Google, no password needed.'
                    : 'You logged in with phone, no password needed.'),
              ),
            ),
          Card(
            child: _loadingPrivacy
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()))
                : Column(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(Iconsax.shield_tick),
                        title: const Text('Profile visible to logged-in users'),
                        subtitle: const Text(
                            'When off, others see "This profile is private".'),
                        value: _profileVisible,
                        onChanged: (v) {
                          final old = _profileVisible;
                          setState(() => _profileVisible = v);
                          _savePrivacy(revert: () => _profileVisible = old);
                        },
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        secondary: const Icon(Iconsax.eye),
                        title: const Text('Show my online status'),
                        subtitle: const Text(
                            'When off, you always appear offline to others.'),
                        value: _showOnline,
                        onChanged: (v) {
                          final old = _showOnline;
                          setState(() => _showOnline = v);
                          _savePrivacy(revert: () => _showOnline = old);
                        },
                      ),
                    ],
                  ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Login Activity',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('Account created: ${_fmt(user?.metadata.creationTime)}'),
                  Text('Last sign-in: ${_fmt(user?.metadata.lastSignInTime)}'),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Iconsax.trash, color: Colors.red),
              title: const Text('Delete Account',
                  style: TextStyle(color: Colors.red)),
              subtitle: const Text('Permanently remove your account'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
              onTap: _deleteAccount,
            ),
          ),
        ],
      ),
    );
  }
}
