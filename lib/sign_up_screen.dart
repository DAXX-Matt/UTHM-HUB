import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'app_background.dart';
import 'validators.dart';
import 'auth_service.dart';
import 'login_screen.dart';
import 'ui_helper.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _auth = AuthService();
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _snack(String m, {bool error = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m),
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

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(() => _auth.signUp(
        email: _email.text, password: _password.text, name: _name.text.trim()));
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
                      'Create account',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkBlue,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text('Join the UTHM Hub community for free',
                        style: TextStyle(color: AppColors.grey, fontSize: 14)),
                    const SizedBox(height: 26),
                    OutlinedButton(
                      onPressed:
                          _loading ? null : () => _run(_auth.signInWithGoogle),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset('assets/images/google.webp',
                              height: 20, width: 20),
                          const SizedBox(width: 10),
                          Text('Sign up with Google',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.text)),
                        ],
                      ),
                    ),
                    _orDivider('Or register with email'),
                    _label('Full Name'),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => Validators.notEmpty(v, 'Name'),
                      decoration: const InputDecoration(
                          hintText: 'Ahmad bin Ali',
                          prefixIcon: Icon(Iconsax.user)),
                    ),
                    const SizedBox(height: 18),
                    _label('Email'),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      validator: Validators.email,
                      decoration: const InputDecoration(
                          hintText: 'name@student.uthm.edu.my',
                          prefixIcon: Icon(Iconsax.sms)),
                    ),
                    const SizedBox(height: 18),
                    _label('Password'),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      validator: Validators.password,
                      decoration: InputDecoration(
                        hintText: 'Minimum 6 characters',
                        prefixIcon: const Icon(Iconsax.lock),
                        suffixIcon: IconButton(
                          icon:
                              Icon(_obscure ? Iconsax.eye_slash : Iconsax.eye),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    GradientButton(
                      label: 'Create Account',
                      loading: _loading,
                      onPressed: _loading ? null : _signup,
                    ),
                    const SizedBox(height: 26),
                    Center(
                      child: GestureDetector(
                        onTap: () => Navigator.pushReplacement(
                            context, fadeRoute(const LoginScreen())),
                        child: RichText(
                          text: TextSpan(
                            style: const TextStyle(
                                color: AppColors.grey, fontSize: 14),
                            children: [
                              const TextSpan(
                                  text: 'Already have an account?  '),
                              TextSpan(
                                text: 'Sign In',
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
