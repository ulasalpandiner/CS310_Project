import 'package:flutter/material.dart';

import '../models/market_user.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/market_ui.dart';

String? _validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) {
    return 'Enter your university email.';
  }
  if (!MarketUser.isCampusEmail(email)) {
    return 'Use a @sabanciuniv.edu email address.';
  }
  return null;
}

String? _validatePassword(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Enter a password.';
  }
  return null;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.authService.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    } catch (error) {
      if (mounted) setState(() => _error = AuthService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _createAccount() {
    FocusScope.of(context).unfocus();
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _SignUpScreen(authService: widget.authService),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MarketPage(
      title: 'CampusMarket',
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _WelcomePanel(),
              const SizedBox(height: AppSpacing.extraLarge),
              const Text('Welcome back', style: AppText.heading),
              const SizedBox(height: AppSpacing.medium),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'University email',
                  hintText: 'name@sabanciuniv.edu',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: _validateEmail,
              ),
              const SizedBox(height: AppSpacing.large),
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                ),
                obscureText: !_showPassword,
                textInputAction: TextInputAction.done,
                validator: _validatePassword,
                onFieldSubmitted: (_) => _logIn(),
              ),
              const SizedBox(height: AppSpacing.large),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null) _AuthFeedback(_error!, isError: true),
              ElevatedButton(
                onPressed: _busy ? null : _logIn,
                child: const Text('Log in'),
              ),
              const SizedBox(height: AppSpacing.small),
              OutlinedButton(
                onPressed: _busy ? null : _createAccount,
                child: const Text('Create an account'),
              ),
              const SizedBox(height: AppSpacing.medium),
              const Text(
                'Use your verified university email to log in.',
                style: AppText.note,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -36,
            bottom: -62,
            child: ExcludeSemantics(
              child: Icon(
                Icons.hub_outlined,
                color: AppColors.white.withAlpha(23),
                size: 208,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.extraLarge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.place_rounded,
                      color: AppColors.lime,
                      size: 17,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'SABANCI CAMPUS',
                        style: AppText.eyebrow.copyWith(color: AppColors.lime),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.medium),
                Text(
                  'Good finds.\nCloser to home.',
                  style: AppText.display.copyWith(color: AppColors.white),
                ),
                const SizedBox(height: AppSpacing.medium),
                Text(
                  'Buy and sell with the Sabancı community.',
                  style: AppText.note.copyWith(color: AppColors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SignUpScreen extends StatefulWidget {
  const _SignUpScreen({required this.authService});
  final AuthService authService;

  @override
  State<_SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<_SignUpScreen> {
  final _nameController = TextEditingController();
  bool _busy = false;
  String? _error;
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.authService.signUp(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } catch (error) {
      if (mounted) setState(() => _error = AuthService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MarketPage(
      title: 'Create account',
      child: Form(
        key: _formKey,
        canPop: !_busy,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _AccountIntro(
                icon: Icons.person_add_alt_1_outlined,
                heading: 'Join your campus marketplace',
                detail: 'Use your @sabanciuniv.edu address to get started.',
              ),
              const SizedBox(height: AppSpacing.large),
              TextFormField(
                controller: _nameController,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter your full name.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.large),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'University email',
                  hintText: 'name@sabanciuniv.edu',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: _validateEmail,
              ),
              const SizedBox(height: AppSpacing.large),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
                textInputAction: TextInputAction.next,
                validator: (value) =>
                    _validatePassword(value) ??
                    ((value?.length ?? 0) < 6
                        ? 'Use at least 6 characters.'
                        : null),
              ),
              const SizedBox(height: AppSpacing.large),
              TextFormField(
                controller: _confirmController,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                ),
                obscureText: true,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Confirm your password.';
                  }
                  if (value != _passwordController.text) {
                    return 'Passwords do not match.';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _signUp(),
              ),
              const SizedBox(height: AppSpacing.large),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null) _AuthFeedback(_error!, isError: true),
              ElevatedButton(
                onPressed: _busy ? null : _signUp,
                child: const Text('Sign up'),
              ),
              const SizedBox(height: AppSpacing.small),
              OutlinedButton(
                onPressed: _busy ? null : () => Navigator.pop(context),
                child: const Text('Back to log in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    super.key,
    required this.authService,
    required this.email,
  });

  final AuthService authService;
  final String email;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _busy = false;
  bool _isError = false;
  String? _message;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      final message = await action();
      if (mounted) setState(() => _message = message);
    } catch (error) {
      if (mounted) {
        setState(() {
          _isError = true;
          _message = AuthService.errorMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deliveryError = widget.authService.verificationDeliveryError;
    return MarketPage(
      title: 'Verify email',
      child: ListView(
        children: [
          _AccountIntro(
            icon: Icons.mark_email_unread_outlined,
            heading: deliveryError == null
                ? 'Check your inbox'
                : 'Request another link',
            detail: deliveryError == null
                ? 'Open the verification link for ${widget.email}, then return here.'
                : 'Use Resend verification email to request a link for ${widget.email}.',
          ),
          const SizedBox(height: AppSpacing.large),
          if (_busy) const LinearProgressIndicator(),
          if (widget.authService.needsNameRetry)
            const _AuthFeedback(
              'Your name could not be saved. We will try again when you check verification.',
              isError: true,
            ),
          if (deliveryError != null && _message == null)
            _AuthFeedback(deliveryError, isError: true),
          if (_message != null) _AuthFeedback(_message!, isError: _isError),
          ElevatedButton(
            onPressed: _busy
                ? null
                : () => _run(
                    () async => await widget.authService.checkVerification()
                        ? null
                        : 'Email is still unverified. Open the verification link first.',
                  ),
            child: const Text('I have verified my email'),
          ),
          const SizedBox(height: AppSpacing.small),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await widget.authService.resendVerification();
                    return 'A new verification link was requested.';
                  }),
            child: const Text('Resend verification email'),
          ),
          const SizedBox(height: AppSpacing.small),
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await widget.authService.signOut();
                    return null;
                  }),
            child: const Text('Back to log in'),
          ),
        ],
      ),
    );
  }
}

class _AuthFeedback extends StatelessWidget {
  const _AuthFeedback(this.message, {required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.small),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: isError ? AppColors.error : AppColors.navy),
      ),
    ),
  );
}

class _AccountIntro extends StatelessWidget {
  const _AccountIntro({
    required this.icon,
    required this.heading,
    required this.detail,
  });

  final IconData icon;
  final String heading;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.large),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.navy, size: 28),
          const SizedBox(height: AppSpacing.small),
          Text(heading, style: AppText.heading),
          const SizedBox(height: AppSpacing.small),
          Text(detail, style: AppText.note),
        ],
      ),
    );
  }
}
