import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';

/// Set a new password after the email OTP has been verified.
/// The actual password change happens in our Cloud Function, which
/// re-checks the OTP server-side before updating the account.
class EmailResetPasswordScreen extends StatefulWidget {
  final String email;
  final String otp;
  const EmailResetPasswordScreen(
      {super.key, required this.email, required this.otp});

  @override
  State<EmailResetPasswordScreen> createState() =>
      _EmailResetPasswordScreenState();
}

class _EmailResetPasswordScreenState extends State<EmailResetPasswordScreen> {
  // URL of the deployed Cloud Function (see deployment steps).
  static const _functionUrl =
      'https://resetpasswordwithotp-7k5wm7bw5q-uc.a.run.app';

  final _formKey = GlobalKey<FormState>();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _loading = false;
  bool _obscureText = true;

  @override
  void dispose() {
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final res = await http.post(
        Uri.parse(_functionUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': widget.email,
          'otp': widget.otp,
          'newPassword': _newPassword.text,
        }),
      );
      final body = json.decode(res.body) as Map<String, dynamic>;

      if (res.statusCode == 200 && body['ok'] == true) {
        if (!mounted) return;
        await showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Password Updated ✓'),
            content: Text('Your password for ${widget.email} has been changed. '
                'Please log in with your new password.'),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        Navigator.popUntil(context, (r) => r.isFirst);
      } else {
        throw Exception(body['error'] ?? 'Unknown error');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Failed: $e'),
        backgroundColor: AppColors.danger,
      ));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Set New Password'),
        backgroundColor: AppColors.darkBlue,
        foregroundColor: AppColors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Icon(Iconsax.key, size: 80, color: AppColors.accent),
                const SizedBox(height: 16),
                Text(
                  'Email verified ✓\nSet a new password for\n${widget.email}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.grey),
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _newPassword,
                  obscureText: _obscureText,
                  validator: (v) {
                    if ((v ?? '').isEmpty) return 'Password is required';
                    if (v!.length < 6) return 'Minimum 6 characters';
                    return null;
                  },
                  decoration: _inputDecoration('New Password'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmPassword,
                  obscureText: _obscureText,
                  validator: (v) =>
                      v != _newPassword.text ? 'Passwords do not match' : null,
                  decoration: _inputDecoration('Confirm Password'),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _save,
                    child: _loading
                        ? const CircularProgressIndicator(
                            color: AppColors.white)
                        : const Text('Save New Password',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.grey),
      filled: true,
      fillColor: AppColors.fieldFill,
      prefixIcon: const Icon(Iconsax.password_check, color: AppColors.accent),
      suffixIcon: IconButton(
        icon: Icon(_obscureText ? Iconsax.eye_slash : Iconsax.eye,
            color: AppColors.grey),
        onPressed: () => setState(() => _obscureText = !_obscureText),
      ),
    );
  }
}
