import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';

const _kRememberKey = 'remember_email';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  // Intro animation: the glass card grows from scale 0 to 1 (100%).
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final Animation<double> _cardScale =
      CurvedAnimation(parent: _intro, curve: Curves.easeOutBack);
  late final Animation<double> _cardFade =
      CurvedAnimation(parent: _intro, curve: const Interval(0, 0.45, curve: Curves.easeOut));
  late final Animation<double> _bgScale = Tween<double>(begin: 1.18, end: 1.0)
      .animate(CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic));

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();

  bool _signup = false;
  bool _remember = false;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _intro.forward();
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kRememberKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        setState(() {
          _email.text = saved;
          _remember = true;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _intro.dispose();
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final name = _name.text.trim();
    final email = _email.text.trim();
    final pass = _pass.text;

    String? err;
    if (_signup && name.isEmpty) {
      err = 'Please enter your name.';
    } else if (!email.contains('@') || !email.contains('.')) {
      err = 'Enter a valid email address.';
    } else if (pass.length < 6) {
      err = 'Password must be at least 6 characters.';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _saveRemembered(email);
      if (_signup) {
        await AuthService.signUp(name: name, email: email, password: pass);
      } else {
        await AuthService.signIn(email, pass);
      }
      // The auth gate in main.dart switches to the app automatically.
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthService.signInWithGoogle();
    } catch (e) {
      if (mounted && !AuthService.isCancelled(e)) {
        setState(() => _error = AuthService.message(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Remembering the email is a convenience: if storage fails, login still works.
  Future<void> _saveRemembered(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_remember) {
        await prefs.setString(_kRememberKey, email);
      } else {
        await prefs.remove(_kRememberKey);
      }
    } catch (_) {}
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Type your email first, then tap "Forgot password".');
      return;
    }
    try {
      await AuthService.resetPassword(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF384E33),
          content: Text('Password reset email sent to $email'),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.message(e));
    }
  }

  void _toggleMode() {
    setState(() {
      _signup = !_signup;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cardWidth = width - 40 > 420 ? 420.0 : width - 40;

    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background photo, slowly settling while the card appears.
          ScaleTransition(
            scale: _bgScale,
            child: Image.asset('assets/images/login_bg.jpg', fit: BoxFit.cover),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.35),
                  Colors.black.withOpacity(0.10),
                  Colors.black.withOpacity(0.45),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: ScaleTransition(
                  scale: _cardScale,
                  child: FadeTransition(
                    opacity: _cardFade,
                    child: SizedBox(width: cardWidth, child: _glassCard()),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Glass card ----------------

  Widget _glassCard() {
    final radius = BorderRadius.circular(38);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 40,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withOpacity(0.26),
                  Colors.white.withOpacity(0.08),
                ],
              ),
              border: Border.all(color: Colors.white.withOpacity(0.8), width: 1.8),
            ),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'FITAI',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFB4D98F),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _signup ? 'Sign up' : 'Login',
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _signup
                        ? 'Create your account to start scanning meals'
                        : 'Welcome back, please login to your account',
                    style: const TextStyle(fontSize: 14.5, color: Colors.white, height: 1.3),
                  ),
                  const SizedBox(height: 26),
                  if (_signup) ...[
                    _field(
                      controller: _name,
                      hint: 'Full name',
                      icon: Icons.badge_outlined,
                      action: TextInputAction.next,
                      capitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _field(
                    controller: _email,
                    hint: 'Email',
                    icon: Icons.person_outline_rounded,
                    keyboard: TextInputType.emailAddress,
                    action: TextInputAction.next,
                  ),
                  const SizedBox(height: 16),
                  _field(
                    controller: _pass,
                    hint: 'Password',
                    icon: _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    obscure: _obscure,
                    onIconTap: () => setState(() => _obscure = !_obscure),
                    action: TextInputAction.done,
                    onSubmit: _submit,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => _remember = !_remember),
                        behavior: HitTestBehavior.opaque,
                        child: Row(
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: _remember
                                    ? const Color(0xFFB4D98F)
                                    : Colors.white.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.7), width: 1.2),
                              ),
                              child: _remember
                                  ? const Icon(Icons.check_rounded,
                                      size: 17, color: Color(0xFF2E4A12))
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            const Text('Remember me',
                                style: TextStyle(color: Colors.white, fontSize: 14)),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (!_signup)
                        GestureDetector(
                          onTap: _forgot,
                          child: const Text(
                            'Forgot password?',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                decoration: TextDecoration.underline,
                                decorationColor: Colors.white38),
                          ),
                        ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.redAccent.withOpacity(0.55)),
                      ),
                      child: Text(_error!,
                          style: const TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _button(),
                  const SizedBox(height: 16),
                  _orDivider(),
                  const SizedBox(height: 16),
                  _googleButton(),
                  const SizedBox(height: 18),
                  Center(
                    child: GestureDetector(
                      onTap: _busy ? null : _toggleMode,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text.rich(
                          TextSpan(
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            children: [
                              TextSpan(
                                text: _signup
                                    ? 'Already have an account? '
                                    : 'Don\u2019t have an account? ',
                              ),
                              TextSpan(
                                text: _signup ? 'Login' : 'Signup',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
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
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    VoidCallback? onIconTap,
    TextInputType? keyboard,
    TextInputAction? action,
    TextCapitalization capitalization = TextCapitalization.none,
    VoidCallback? onSubmit,
  }) {
    return Container(
      height: 58,
      padding: const EdgeInsets.only(left: 22, right: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withOpacity(0.6), width: 1.2),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscure,
              keyboardType: keyboard,
              textInputAction: action,
              textCapitalization: capitalization,
              autocorrect: false,
              enableSuggestions: !obscure,
              cursorColor: Colors.white,
              style: const TextStyle(color: Colors.white, fontSize: 15.5),
              onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 15),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
          IconButton(
            onPressed: onIconTap,
            icon: Icon(icon, color: Colors.white, size: 26),
            splashRadius: 22,
          ),
        ],
      ),
    );
  }

  Widget _orDivider() {
    final line = Expanded(
      child: Container(height: 1, color: Colors.white.withOpacity(0.35)),
    );
    return Row(
      children: [
        line,
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('or', style: TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        line,
      ],
    );
  }

  Widget _googleButton() {
    return GestureDetector(
      onTap: _busy ? null : _google,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withOpacity(0.65), width: 1.2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: const Text(
                'G',
                style: TextStyle(
                  color: Color(0xFF4285F4),
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  height: 1.1,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Continue with Google',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _button() {
    return GestureDetector(
      onTap: _busy ? null : _submit,
      child: Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [Color(0xFFB4C66E), Color(0xFF4B7A12)],
          ),
          border: Border.all(color: Colors.white.withOpacity(0.75), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4B7A12).withOpacity(0.45),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: _busy
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
              )
            : Text(
                _signup ? 'Create account' : 'Login',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}
