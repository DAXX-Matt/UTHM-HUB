import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'auth_service.dart';

/// Set a new password. The user MUST already be signed in
/// (we arrive here right after phone-OTP verification).
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _auth = AuthService();
  bool _loading = false;
  bool _obscureText = true;

  @override
  void dispose() {
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await _auth.updatePassword(_newPassword.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Password updated successfully! You are now logged in.'),
        backgroundColor: AppColors.online,
      ));
      Navigator.popUntil(context, (route) => route.isFirst);
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.message),
        backgroundColor: AppColors.danger,
      ));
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
        automaticallyImplyLeading: false,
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
                const Text(
                  'Phone verified ✓\nNow set your new password.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.grey),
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
                  validator: (v) {
                    if (v != _newPassword.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                  decoration: _inputDecoration('Confirm Password'),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _updatePassword,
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
