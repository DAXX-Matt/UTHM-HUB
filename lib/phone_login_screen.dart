import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'auth_service.dart';
import 'reset_password_screen.dart';
import 'ui_helper.dart';

/// One screen, two jobs:
///  - forPasswordReset = false  -> Login with phone number
///  - forPasswordReset = true   -> Forgot password: verify phone, then
///                                 set a new password while signed in.
class PhoneLoginScreen extends StatefulWidget {
  final bool forPasswordReset;
  const PhoneLoginScreen({super.key, this.forPasswordReset = false});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _auth = AuthService();

  String _verificationId = '';
  String _sentTo = '';
  bool _codeSent = false;
  bool _busy = false;
  String? _status;
  bool _statusIsError = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _setStatus(String? msg, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _status = msg;
      _statusIsError = error;
    });
  }

  Future<void> _sendCode() async {
    String phone;
    try {
      phone = AuthService.normalizeMalaysianPhone(_phoneCtrl.text);
    } on AuthException catch (e) {
      _setStatus(e.message, error: true);
      return;
    }

    setState(() => _busy = true);
    _setStatus('Sending code to $phone ...');
    await _auth.verifyPhone(
      phoneNumber: phone,
      codeSent: (id) {
        if (!mounted) return;
        setState(() {
          _verificationId = id;
          _sentTo = phone;
          _codeSent = true;
          _busy = false;
        });
        _setStatus(null);
      },
      onError: (e) {
        if (!mounted) return;
        setState(() => _busy = false);
        _setStatus(_auth.phoneError(e), error: true);
      },
      onAutoVerified: (credential) => _completeSignIn(credential: credential),
    );
  }

  Future<void> _verifyCode() async {
    if (_otpCtrl.text.trim().length < 6) {
      _setStatus('Please enter the 6-digit code', error: true);
      return;
    }
    await _completeSignIn();
  }

  Future<void> _completeSignIn({PhoneAuthCredential? credential}) async {
    setState(() => _busy = true);
    _setStatus('Verifying...');
    try {
      if (credential != null) {
        await _auth.signInWithPhoneAuthCredential(credential);
      } else {
        await _auth.signInWithSmsCode(
          verificationId: _verificationId,
          smsCode: _otpCtrl.text.trim(),
        );
      }
      if (!mounted) return;

      if (widget.forPasswordReset) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ResetPasswordScreen()),
        );
      } else {
        Navigator.popUntil(context, (r) => r.isFirst);
      }
    } on AuthException catch (e) {
      _setStatus(e.message, error: true);
    } on FirebaseAuthException catch (e) {
      _setStatus(_auth.phoneError(e), error: true);
    } catch (e) {
      _setStatus('Failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title =
        widget.forPasswordReset ? 'Reset via Phone' : 'Login with Phone';
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.darkBlue,
        foregroundColor: AppColors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              _stepIndicator(),
              const SizedBox(height: 28),

              // ---------- OTP / verification image ----------
              // Uses assets/images/otp_verification.png. If the asset is
              // missing, it gracefully falls back to a themed icon so the
              // screen never shows a broken-image box.
              Center(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.accent.withValues(alpha: 0.16),
                        AppColors.accent.withValues(alpha: 0.06),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: _codeSent
                      ? Image.asset(
                          'assets/images/otp.png',
                          height: 96,
                          width: 96,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(Iconsax.shield_tick,
                                  color: AppColors.accent, size: 50),
                        )
                      : Icon(
                          widget.forPasswordReset
                              ? Iconsax.key
                              : Iconsax.mobile,
                          color: AppColors.accent,
                          size: 50,
                        ),
                ),
              ),
              const SizedBox(height: 22),

              Text(
                _codeSent ? 'Enter the code' : 'Your phone number',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkBlue),
              ),
              const SizedBox(height: 8),
              Text(
                _codeSent
                    ? 'We sent a 6-digit code to\n$_sentTo'
                    : (widget.forPasswordReset
                        ? 'Use your registered phone number. After verification you can set a new password right away.'
                        : 'Only numbers linked to a UTHM Hub account can log in.'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13.5, color: AppColors.grey, height: 1.5),
              ),
              const SizedBox(height: 26),

              // ---------- input ----------
              if (!_codeSent)
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Text('🇲🇾 +60',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        width: 1,
                        height: 26,
                        color: AppColors.border,
                      ),
                      Expanded(
                        child: TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          style:
                              const TextStyle(fontSize: 15, letterSpacing: 0.5),
                          decoration: const InputDecoration(
                            hintText: '12 345 6789',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                TextField(
                  controller: _otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 12),
                  decoration: InputDecoration(
                    hintText: '••••••',
                    counterText: '',
                    filled: true,
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: AppColors.accent, width: 2),
                    ),
                  ),
                ),

              if (_status != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: (_statusIsError ? AppColors.danger : Colors.green)
                        .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _statusIsError
                            ? Iconsax.info_circle
                            : Iconsax.tick_circle,
                        size: 16,
                        color: _statusIsError ? AppColors.danger : Colors.green,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _status!,
                          style: TextStyle(
                              fontSize: 12.5,
                              color: _statusIsError
                                  ? AppColors.danger
                                  : Colors.green),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),

              GradientButton(
                label: _codeSent ? 'Verify Code' : 'Send OTP Code',
                icon: _codeSent ? Iconsax.shield_tick : Iconsax.send_1,
                loading: _busy,
                onPressed: _busy ? null : (_codeSent ? _verifyCode : _sendCode),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          setState(() {
                            _codeSent = false;
                            _otpCtrl.clear();
                          });
                          _setStatus(null);
                        },
                  child: Text('Change number / resend code',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600, fontSize: 13.5)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------- step indicator: 1 Phone -> 2 Verify ----------
  Widget _stepIndicator() {
    Widget dot(String n, String label, bool active) => Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: active ? AppColors.accent : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                    color: active ? AppColors.accent : AppColors.border),
              ),
              child: Center(
                child: Text(n,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : AppColors.grey)),
              ),
            ),
            const SizedBox(width: 6),
            Text(label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: active ? AppColors.darkBlue : AppColors.grey)),
          ],
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dot('1', 'Phone', !_codeSent),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          width: 36,
          height: 2,
          color: _codeSent ? AppColors.accent : AppColors.border,
        ),
        dot('2', 'Verify', _codeSent),
      ],
    );
  }
}
