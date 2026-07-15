import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:iconsax/iconsax.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';
import 'notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _auth = AuthService();
  bool _notifications = true;
  bool _savingNotif = false;
  String _language = 'English';
  String _phone = '';

  @override
  void initState() {
    super.initState();
    _phone = FirebaseAuth.instance.currentUser?.phoneNumber ?? '';
    _loadNotifPref();
  }

  Future<void> _loadNotifPref() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final enabled = (doc.data()?['notificationsEnabled'] ?? true) == true;
      if (mounted) setState(() => _notifications = enabled);
    } catch (_) {}
  }

  Future<void> _setNotifications(bool v) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final old = _notifications;
    setState(() {
      _notifications = v;
      _savingNotif = true;
    });
    try {
      await NotificationService().setEnabled(uid, v);
      if (mounted) {
        _snack(v ? 'Notifications enabled.' : 'Notifications turned off.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _notifications = old);
        _snack('Could not update notifications. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _savingNotif = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ---------- PHONE OPTIONS (when a number already exists) ----------
  void _phoneOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Iconsax.edit),
              title: const Text('Change phone number'),
              subtitle: const Text('Verify a new number by OTP'),
              onTap: () {
                Navigator.pop(c);
                _startLinkPhone(isChange: true);
              },
            ),
            ListTile(
              leading: const Icon(Iconsax.trash, color: Colors.red),
              title: const Text('Remove phone number',
                  style: TextStyle(color: Colors.red)),
              subtitle: const Text('Unlink this number from your account'),
              onTap: () {
                Navigator.pop(c);
                _removePhone();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _removePhone() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove phone number'),
        content: const Text(
            'You will no longer be able to sign in with this phone number. Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _auth.unlinkPhone();
      if (mounted) {
        setState(() =>
            _phone = FirebaseAuth.instance.currentUser?.phoneNumber ?? '');
        _snack('Phone number removed.');
      }
    } on AuthException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Failed to remove phone: $e');
    }
  }

  // ---------- LINK / CHANGE PHONE NUMBER ----------
  void _startLinkPhone({bool isChange = false}) {
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    String verificationId = '';
    bool codeSent = false;
    bool busy = false;
    String? status;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheet) {
            Future<void> sendCode() async {
              String raw;
              try {
                raw = AuthService.normalizeMalaysianPhone(phoneCtrl.text);
              } on AuthException catch (e) {
                setSheet(() => status = e.message);
                return;
              }
              setSheet(() {
                busy = true;
                status = 'Sending code...';
              });
              await _auth.verifyPhone(
                phoneNumber: raw,
                codeSent: (id) {
                  verificationId = id;
                  setSheet(() {
                    codeSent = true;
                    busy = false;
                    status = 'Code sent to $raw';
                  });
                },
                onError: (e) {
                  setSheet(() {
                    busy = false;
                    status = _auth.phoneError(e);
                  });
                },
              );
            }

            Future<void> verifyAndLink() async {
              if (otpCtrl.text.trim().length < 6) {
                setSheet(() => status = 'Please enter the 6-digit code');
                return;
              }
              setSheet(() {
                busy = true;
                status = 'Verifying...';
              });
              try {
                if (isChange) {
                  await _auth.updatePhoneNumber(
                      verificationId, otpCtrl.text.trim());
                } else {
                  await _auth.linkPhone(verificationId, otpCtrl.text.trim());
                }
                if (mounted) {
                  setState(() => _phone =
                      FirebaseAuth.instance.currentUser?.phoneNumber ?? '');
                }
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (mounted) {
                  _snack(isChange
                      ? 'Phone number updated successfully.'
                      : 'Phone number linked successfully.');
                }
              } on AuthException catch (e) {
                setSheet(() {
                  busy = false;
                  status = e.message;
                });
              } on FirebaseAuthException catch (e) {
                setSheet(() {
                  busy = false;
                  status = _auth.phoneError(e);
                });
              } catch (e) {
                setSheet(() {
                  busy = false;
                  status = 'Failed: $e';
                });
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      codeSent
                          ? 'Enter OTP Code'
                          : (isChange
                              ? 'Change Phone Number'
                              : 'Link Phone Number'),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  if (!codeSent)
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone number',
                        hintText: 'e.g. 0123456789 (Malaysia +60)',
                        prefixIcon: Icon(Iconsax.call),
                        border: OutlineInputBorder(),
                      ),
                    )
                  else
                    TextField(
                      controller: otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: '6-digit code',
                        prefixIcon: Icon(Iconsax.shield_tick),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  if (status != null) ...[
                    const SizedBox(height: 4),
                    Text(status!,
                        style: TextStyle(
                            fontSize: 13,
                            color: status!.toLowerCase().contains('sent') ||
                                    status!.toLowerCase().contains('verifying')
                                ? Colors.green
                                : Colors.red)),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed:
                        busy ? null : (codeSent ? verifyAndLink : sendCode),
                    child: busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text(codeSent ? 'Verify & Link' : 'Send Code'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              secondary: const Icon(Iconsax.notification),
              title: const Text('Notifications'),
              subtitle: Text(_savingNotif
                  ? 'Updating...'
                  : 'Enable push notifications for new messages'),
              value: _notifications,
              onChanged: _savingNotif ? null : _setNotifications,
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Iconsax.call),
              title: const Text('Phone Number'),
              subtitle: Text(_phone.isEmpty
                  ? 'Link a phone number to sign in by phone later'
                  : '$_phone  ·  Tap to change or remove'),
              trailing: _phone.isEmpty
                  ? const Icon(Icons.arrow_forward_ios, size: 14)
                  : const Icon(Icons.check_circle, color: Colors.green),
              onTap: _phone.isEmpty ? () => _startLinkPhone() : _phoneOptions,
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Iconsax.language_square),
              title: const Text('Language'),
              subtitle: Text(_language),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
              onTap: _pickLanguage,
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Iconsax.info_circle),
              title: const Text('About'),
              subtitle: const Text('UTHM Hub v1.5.6'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
              onTap: _showAbout,
            ),
          ),
        ],
      ),
    );
  }

  void _pickLanguage() {
    showModalBottomSheet(
      context: context,
      builder: (c) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: const Text('English'),
            trailing: _language == 'English' ? const Icon(Icons.check) : null,
            onTap: () {
              setState(() => _language = 'English');
              Navigator.pop(c);
            },
          ),
          ListTile(
            title: const Text('Bahasa Melayu'),
            trailing:
                _language == 'Bahasa Melayu' ? const Icon(Icons.check) : null,
            onTap: () {
              setState(() => _language = 'Bahasa Melayu');
              Navigator.pop(c);
            },
          ),
        ],
      ),
    );
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'UTHM Hub',
      applicationVersion: '1.5.6',
      children: const [
        SizedBox(height: 12),
        Text('Campus marketplace, services & transport.'),
        SizedBox(height: 8),
        Text('Contact: matthewtampubolon1606@gmail.com'),
      ],
    );
  }
}
