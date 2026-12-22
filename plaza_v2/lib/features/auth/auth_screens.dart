import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/env.dart';
import '../../core/providers.dart';
import '../../core/router/router.dart' show passwordRecovery, rememberReturn;
import '../../core/router/web_links.dart';
import '../../core/theme/theme.dart';
import '../../core/campus.dart';
import '../campus/campus_picker.dart';
import 'auth_widgets.dart';

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.title, required this.subtitle, required this.children, this.onBack, this.showBack = true});
  final VoidCallback? onBack;
  final bool showBack;
  final String title, subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: showBack
              ? BackButton(onPressed: onBack ?? () => context.canPop() ? context.pop() : context.go('/welcome'))
              : null,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 32), children: [
                Text(title, style: context.text.displaySmall),
                const SizedBox(height: 8),
                Text(subtitle, style: context.text.bodyLarge?.copyWith(color: context.plaza.muted)),
                const SizedBox(height: 32),
                ...children,
              ]),
            ),
          ),
        ),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 8, top: 4), child: Text(text, style: context.text.titleSmall));
}

String _friendly(Object e) {
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'That email and password don\'t match.';
    if (m.contains('signups not allowed')) return 'There\'s no Plaza account with that email. Create one instead.';
    if (m.contains('expired') || m.contains('token')) return 'That code is wrong or has expired. Check it, or send a new one.';
    if (m.contains('rate limit') || m.contains('security purposes')) return 'Too many tries. Wait a minute, then try again.';
    if (m.contains('sending')) return 'We couldn\'t send the email. Try again shortly, or use Google.';
    if (m.contains('already registered')) return 'An account with this email already exists.';
    if (m.contains('email not confirmed')) return 'Confirm your email first — check your inbox.';
    return e.message;
  }
  return 'Something went wrong. Check your connection and try again.';
}

/// Which code we are waiting for.
enum _CodeFor { signUp, signIn, reset }

mixin _AuthActions<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? error;
  GoTrueClient get auth => ref.read(supabaseProvider).auth;
  String get back => returnPath(GoRouterState.of(context).uri);

  /// Runs [work], showing a friendly message if it fails. True on success.
  Future<bool> run(Future<void> Function() work) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await work();
      return true;
    } catch (e) {
      if (mounted) setState(() => error = _friendly(e));
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> google() async {
    final from = back;
    await run(() async {
      await rememberReturn(from); // the browser leaves Plaza and comes back to "/"
      await auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? Uri.base.origin : 'io.supabase.plazapro://login-callback/',
      );
    });
  }

  Future<void> sendCode(String email, _CodeFor purpose) => switch (purpose) {
        _CodeFor.signUp => auth.signInWithOtp(email: email),
        _CodeFor.signIn => auth.signInWithOtp(email: email, shouldCreateUser: false),
        _CodeFor.reset => auth.resetPasswordForEmail(email),
      };

  Future<bool> checkCode(String email, String code, _CodeFor purpose) => run(() async {
        if (purpose == _CodeFor.reset) passwordRecovery = true; // go to "new password" next
        try {
          await auth.verifyOTP(email: email, token: code, type: purpose == _CodeFor.reset ? OtpType.recovery : OtpType.email);
        } catch (_) {
          passwordRecovery = false;
          rethrow;
        }
      });
}

class _CodeStep extends StatelessWidget {
  const _CodeStep({required this.email, required this.state, required this.purpose, required this.onChange});
  final String email;
  final _AuthActions state;
  final _CodeFor purpose;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: 'Check your email',
        subtitle: 'Enter the 6-digit code we sent to $email. If it isn\'t there in a minute, look in spam.',
        onBack: onChange,
        children: [
          if (state.error != null) ...[_ErrorBox(state.error!), const SizedBox(height: 16)],
          CodeEntry(
            key: const ValueKey('code'), // keeps its countdown when the error box appears
            busy: state.busy,
            hasError: state.error != null,
            onSubmit: (c) => state.checkCode(email, c, purpose),
            onResend: () => state.run(() => state.sendCode(email, purpose)),
          ),
          TextButton(onPressed: onChange, child: const Text('Use a different email')),
        ],
      );
}

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});
  @override
  ConsumerState<SignInScreen> createState() => _SignInState();
}

class _SignInState extends ConsumerState<SignInScreen> with _AuthActions {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;
  _CodeFor? _code;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // The router leaves this page by itself once someone is signed in.
  void _submit() {
    if (_form.currentState!.validate()) {
      run(() => auth.signInWithPassword(email: _email.text.trim(), password: _password.text));
    }
  }

  Future<void> _withCode(_CodeFor purpose) async {
    if (!_validEmail(_email.text)) return setState(() => error = 'Enter your email first, then we\'ll send the code.');
    if (await run(() => sendCode(_email.text.trim(), purpose)) && mounted) setState(() => _code = purpose);
  }

  @override
  Widget build(BuildContext context) {
    if (_code != null) {
      return _CodeStep(
        email: _email.text.trim(),
        state: this,
        purpose: _code!,
        onChange: () => setState(() {
          _code = null;
          error = null;
        }),
      );
    }
    final failedGoogle = GoRouterState.of(context).uri.queryParameters['problem'] == 'google';
    final message = error ?? (failedGoogle && !busy ? 'Google sign-in didn\'t finish. Try again or use your email.' : null);
    return _AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Sign in to pick up where you left off.',
      children: [
        GoogleButton(onPressed: busy ? null : google),
        const OrDivider(),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const _Label('Email'),
              _EmailField(_email),
              const SizedBox(height: 16),
              const _Label('Password'),
              TextFormField(
                controller: _password,
                obscureText: _hide,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(hintText: 'Your password', suffixIcon: _eye(_hide, () => setState(() => _hide = !_hide))),
                validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
              ),
            ]),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: busy ? null : () => _withCode(_CodeFor.reset), child: const Text('Forgot password?')),
        ),
        if (message != null) _ErrorBox(message),
        const SizedBox(height: 12),
        FilledButton(onPressed: busy ? null : _submit, child: busy ? const Spinner() : const Text('Sign in')),
        const SizedBox(height: 4),
        TextButton(onPressed: busy ? null : () => _withCode(_CodeFor.signIn), child: const Text('Email me a code instead')),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.pushReplacement(withReturn('/sign-up', back)),
          child: const Text('New to Plaza? Create an account'),
        ),
      ],
    );
  }
}

/// Step 1 of 3: the email. Step 2 is the code; step 3 is [FinishAccountScreen].
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});
  @override
  ConsumerState<SignUpScreen> createState() => _SignUpState();
}

class _SignUpState extends ConsumerState<SignUpScreen> with _AuthActions {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (!_form.currentState!.validate()) return;
    if (await run(() => sendCode(_email.text.trim(), _CodeFor.signUp)) && mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return _CodeStep(
        email: _email.text.trim(),
        state: this,
        purpose: _CodeFor.signUp,
        onChange: () => setState(() {
          _sent = false;
          error = null;
        }),
      );
    }
    return _AuthScaffold(
      title: 'Create your account',
      subtitle: 'First, let\'s confirm your email.',
      children: [
        GoogleButton(onPressed: busy ? null : google),
        const OrDivider(),
        const _Label('Email'),
        Form(key: _form, child: _EmailField(_email, onSubmitted: _next)),
        const SizedBox(height: 16),
        if (error != null) ...[_ErrorBox(error!), const SizedBox(height: 12)],
        FilledButton(onPressed: busy ? null : _next, child: busy ? const Spinner() : const Text('Send my code')),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.pushReplacement(withReturn('/sign-in', back)),
          child: const Text('Already have an account? Sign in'),
        ),
        const SizedBox(height: 8),
        const _TermsNote(),
      ],
    );
  }
}

/// Step 3: shown after the email is confirmed, until there is a name on the account.
class FinishAccountScreen extends ConsumerStatefulWidget {
  const FinishAccountScreen({super.key});
  @override
  ConsumerState<FinishAccountScreen> createState() => _FinishAccountState();
}

class _FinishAccountState extends ConsumerState<FinishAccountScreen> with _AuthActions {
  late Campus _campus = ref.read(campusProvider);
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final name = _name.text.trim(), phone = _phone.text.trim();
    await run(() async {
      // The profile first: once the account has a name, the router moves on.
      await ref.read(campusProvider.notifier).choose(_campus);
      await ref.read(repoProvider).updateProfile({'full_name': name, 'campus_id': _campus.id, if (phone.isNotEmpty) 'phone_number': phone});
      await auth.updateUser(UserAttributes(password: _password.text, data: {
        'full_name': name,
        'campus_id': _campus.id,
        if (phone.isNotEmpty) 'phone_number': phone,
      }));
      ref.invalidate(myProfileProvider);
    });
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: 'Almost done',
        subtitle: 'Your email is confirmed. Tell people who they\'re dealing with.',
        showBack: false,
        children: [
          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const _Label('Full name'),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(hintText: 'Amina Yusuf'),
                  validator: (v) => (v ?? '').trim().length < 3 ? 'Enter your full name' : null,
                ),
                const SizedBox(height: 16),
                const _Label('Which campus are you at or near?'),
                CampusField(value: _campus, onChanged: (c) => setState(() => _campus = c)),
                const SizedBox(height: 16),
                const _Label('WhatsApp number (optional)'),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: const InputDecoration(hintText: '0803 000 0000'),
                  validator: (v) {
                    final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                    return d.isEmpty || (d.length >= 10 && d.length <= 15) ? null : 'Check this number';
                  },
                ),
                const SizedBox(height: 16),
                const _Label('Password'),
                TextFormField(
                  controller: _password,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                      hintText: 'At least 8 characters', suffixIcon: _eye(_hide, () => setState(() => _hide = !_hide))),
                  validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
                ),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          if (error != null) ...[_ErrorBox(error!), const SizedBox(height: 12)],
          FilledButton(onPressed: busy ? null : _submit, child: busy ? const Spinner() : const Text('Create account')),
          const SizedBox(height: 4),
          TextButton(onPressed: busy ? null : () => run(() => auth.signOut()), child: const Text('Not now, sign out')),
        ],
      );
}

/// Asked once after a new Google sign-in, which skips [FinishAccountScreen].
class ChooseCampusScreen extends ConsumerStatefulWidget {
  const ChooseCampusScreen({super.key});
  @override
  ConsumerState<ChooseCampusScreen> createState() => _ChooseCampusState();
}

class _ChooseCampusState extends ConsumerState<ChooseCampusScreen> with _AuthActions {
  late Campus _campus = ref.read(campusProvider);

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: 'Which campus are you at or near?',
        subtitle: 'You\'ll see lodges, items and people around it. You don\'t have to be a student.',
        showBack: false,
        children: [
          CampusField(value: _campus, onChanged: (c) => setState(() => _campus = c)),
          const SizedBox(height: 20),
          if (error != null) ...[_ErrorBox(error!), const SizedBox(height: 12)],
          FilledButton(
            onPressed: busy ? null : () => run(() => saveMyCampus(ref, _campus)),
            child: busy ? const Spinner() : const Text('Continue'),
          ),
        ],
      );
}

/// Makes [c] the signed-in person's own campus, and shows it.
Future<void> saveMyCampus(WidgetRef ref, Campus c) async {
  final auth = ref.read(supabaseProvider).auth;
  await ref.read(repoProvider).updateProfile({'campus_id': c.id});
  await ref.read(campusProvider.notifier).choose(c);
  await auth.updateUser(UserAttributes(data: {'campus_id': c.id})); // last: the router moves on after this
}

bool _validEmail(String v) => RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim());

Widget _eye(bool hidden, VoidCallback toggle) => IconButton(
      tooltip: hidden ? 'Show password' : 'Hide password',
      icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
      onPressed: toggle,
    );

class _EmailField extends StatelessWidget {
  const _EmailField(this.controller, {this.onSubmitted});
  final TextEditingController controller;
  final VoidCallback? onSubmitted;
  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        autofillHints: const [AutofillHints.email],
        onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        decoration: const InputDecoration(hintText: 'you@example.com'),
        validator: (v) => _validEmail(v ?? '') ? null : 'Enter a valid email',
      );
}

class _TermsNote extends StatelessWidget {
  const _TermsNote();
  @override
  Widget build(BuildContext context) {
    Widget link(String label, String path) => InkWell(
          onTap: () => launchUrl(Uri.parse('${Env.webAppUrl}/$path'), mode: LaunchMode.externalApplication),
          child: Text(label, style: context.text.bodySmall?.copyWith(color: context.plaza.accentText, fontWeight: FontWeight.w600)),
        );
    return Wrap(alignment: WrapAlignment.center, children: [
      Text('By continuing you agree to the ', style: context.text.bodySmall),
      link('Terms', 'terms'),
      Text(' and ', style: context.text.bodySmall),
      link('Privacy Policy', 'privacy'),
      Text('.', style: context.text.bodySmall),
    ]);
  }
}

/// Shown after a password-reset code or link.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});
  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordState();
}

class _NewPasswordState extends ConsumerState<NewPasswordScreen> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_password.text.length < 8) return setState(() => _error = 'Use at least 8 characters');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(supabaseProvider).auth.updateUser(UserAttributes(password: _password.text));
      passwordRecovery = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed')));
      context.go('/');
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: 'Choose a new password',
        subtitle: 'You\'ll use it the next time you sign in.',
        children: [
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(hintText: 'At least 8 characters'),
          ),
          const SizedBox(height: 20),
          if (_error != null) _ErrorBox(_error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const Spinner() : const Text('Save password')),
        ],
      );
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: context.colors.error.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.error_outline_rounded, color: context.colors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: context.text.bodyMedium?.copyWith(color: context.colors.error))),
        ]),
      );
}
