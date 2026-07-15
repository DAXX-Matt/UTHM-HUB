import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'app_background.dart';
import 'validators.dart';
import 'auth_service.dart';
import 'sign_up_screen.dart';
import 'forgot_password_screen.dart';
import 'ui_helper.dart';
import 'phone_login_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _auth = AuthService();
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool error = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.danger : AppColors.accent,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _loading = true);
    try {
      await action();
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } on AuthException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(
        () => _auth.signIn(email: _email.text, password: _password.text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.darkBlue,
        elevation: 0,
      ),
      body: AppBackground(
        asset: 'assets/images/bg_auth.png',
        scrim: Colors.white.withValues(alpha: 0.86),
        child: SafeArea(
        child: FadeSlideIn(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 4, 28, 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandHeader(),
                  const SizedBox(height: 30),
                  Text(
                    'Welcome back',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkBlue,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text('Sign in to your UTHM Hub account',
                      style: TextStyle(color: AppColors.grey, fontSize: 14)),
                  const SizedBox(height: 26),

                  // ---------- social: side by side ----------
                  Row(
                    children: [
                      Expanded(
                        child: _socialButton(
                          onTap: _loading
                              ? null
                              : () => _run(_auth.signInWithGoogle),
                          child: Image.asset('assets/images/google.webp',
                              height: 20, width: 20),
                          label: 'Google',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _socialButton(
                          onTap: _loading
                              ? null
                              : () => Navigator.push(
                                  context, fadeRoute(const PhoneLoginScreen())),
                          child: Image.asset('assets/images/phone_logo.png',
                              height: 20,
                              width: 20,
                              color: AppColors.darkBlue,
                              errorBuilder: (c, e, st) => const Icon(
                                  Iconsax.mobile,
                                  size: 20,
                                  color: AppColors.darkBlue)),
                          label: 'Phone',
                        ),
                      ),
                    ],
                  ),
                  _orDivider('Or continue with email'),

                  _label('Email'),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    validator: Validators.email,
                    decoration: const InputDecoration(
                      hintText: 'name@gmail.com',
                      prefixIcon: Icon(Iconsax.sms),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _label('Password'),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    validator: Validators.password,
                    decoration: InputDecoration(
                      hintText: 'Your password',
                      prefixIcon: const Icon(Iconsax.lock),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure ? Iconsax.eye_slash : Iconsax.eye),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.push(
                          context, fadeRoute(const ForgotPasswordScreen())),
                      child: Text('Forgot Password?',
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  GradientButton(
                    label: 'Log In',
                    loading: _loading,
                    onPressed: _loading ? null : _login,
                  ),
                  const SizedBox(height: 26),
                  Center(
                    child: GestureDetector(
                      onTap: () => Navigator.pushReplacement(
                          context, fadeRoute(const SignupScreen())),
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                              color: AppColors.grey, fontSize: 14),
                          children: [
                            const TextSpan(text: 'Don\'t have an account?  '),
                            TextSpan(
                              text: 'Sign Up',
                              style: GoogleFonts.plusJakartaSans(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
        ),
    );
  }

  Widget _socialButton(
      {required VoidCallback? onTap,
      required Widget child,
      required String label}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              child,
              const SizedBox(width: 8),
              Text(label,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _orDivider(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Row(children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(text,
                style: const TextStyle(color: AppColors.grey, fontSize: 12.5)),
          ),
          const Expanded(child: Divider()),
        ]),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t,
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                color: AppColors.text)),
      );
}
