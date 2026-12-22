import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'saved_login.dart';
import 'session.dart';
import 'style.dart';

enum _Mode { login, request, reset }

class LoginPage extends StatefulWidget {
  const LoginPage(this.session, {super.key});
  final Session session;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _identity = TextEditingController();
  final _recoveryEmail = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  late final saved = SavedLogin(widget.session.base);
  _Mode mode = _Mode.login;
  bool busy = false, hidden = true;
  bool remember = false, changed = false, autofilled = false;
  String? error, notice;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _usernamePattern = RegExp(r'^[A-Za-z0-9_.-]{1,120}$');

  @override
  void initState() {
    super.initState();
    notice = widget.session.message;
    restore();
  }

  Future<void> restore() async {
    try {
      final pair = await saved.read();
      if (!mounted ||
          busy ||
          changed ||
          mode != _Mode.login ||
          pair == null ||
          _identity.text.isNotEmpty ||
          _password.text.isNotEmpty) {
        return;
      }
      setState(() {
        _identity.text = pair.$1;
        _password.text = pair.$2;
        remember = true;
        autofilled = true;
      });
    } catch (_) {
      if (mounted && !busy) {
        setState(
            () => notice = 'Saved login unavailable. Please sign in manually.');
      }
    }
  }

  Future<void> toggle(bool value) async {
    if (busy) return;
    setState(() {
      remember = value;
      changed = true;
      if (!value && autofilled) {
        _password.clear();
        autofilled = false;
      }
    });
    if (!value) {
      try {
        await saved.forget();
      } catch (_) {
        if (mounted) {
          setState(() {
            remember = true;
            error = 'Could not remove your saved login. Please retry.';
          });
        }
      }
    }
  }

  void change(_Mode next, [String? message]) {
    FocusScope.of(context).unfocus();
    // Recovery continues to use the account email. Keep the login username.
    if (next == _Mode.request &&
        _emailPattern.hasMatch(_identity.text.trim())) {
      _recoveryEmail.text = _identity.text.trim();
    }
    _password.clear();
    _code.clear();
    setState(() {
      mode = next;
      hidden = true;
      changed = true;
      autofilled = false;
      notice = message;
      error = null;
    });
  }

  Future<void> submit() async {
    if (busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      hidden = true;
      error = null;
      notice = null;
    });
    try {
      switch (mode) {
        case _Mode.login:
          final identity = _identity.text.trim(), secret = _password.text;
          final messenger = ScaffoldMessenger.of(context);
          final save = remember;
          await widget.session.login(identity, secret);
          TextInput.finishAutofillContext(shouldSave: !SavedLogin.available);
          if (save) {
            try {
              await saved.save(identity, secret);
            } catch (_) {
              if (messenger.mounted) {
                messenger.showSnackBar(const SnackBar(
                    content: Text('Signed in, but login could not be saved.')));
              }
            }
          }
        case _Mode.request:
          await widget.session.requestReset(_recoveryEmail.text);
          if (mounted) {
            change(_Mode.reset,
                'If your account exists, check your email or ask your administrator for a reset code.');
          }
        case _Mode.reset:
          await widget.session.reset(_code.text, _password.text);
          remember = false;
          var feedback = 'Password changed. Sign in with your new password.';
          try {
            await saved.forget();
          } catch (_) {
            feedback =
                'Password changed. Clear the saved login and sign in again.';
            remember = true;
          }
          if (mounted) change(_Mode.login, feedback);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    _identity.dispose();
    _recoveryEmail.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Widget label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            )),
      );

  Widget identityField(bool login) => TextFormField(
        key: ValueKey(login ? 'username' : 'recovery-email'),
        controller: login ? _identity : _recoveryEmail,
        enabled: !busy,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: login ? TextInputType.text : TextInputType.emailAddress,
        textInputAction: login ? TextInputAction.next : TextInputAction.done,
        autofillHints: login
            ? const [AutofillHints.username]
            : const [AutofillHints.email],
        onChanged: (_) {
          changed = true;
          if (login && autofilled) {
            _password.clear();
            autofilled = false;
          }
        },
        onFieldSubmitted: login ? null : (_) => submit(),
        validator: (value) {
          final v = value?.trim() ?? '';
          if (login) {
            if (_usernamePattern.hasMatch(v) || _emailPattern.hasMatch(v)) {
              return null;
            }
            return 'Enter a valid username.';
          }
          return _emailPattern.hasMatch(v)
              ? null
              : 'Enter your registered email.';
        },
        decoration: InputDecoration(
          hintText: login ? 'Enter username' : 'Registered email',
          prefixIcon: Icon(
              login ? Icons.person_outline_rounded : Icons.mail_outline_rounded,
              size: 21),
        ),
      );

  Widget passwordField(bool login) => TextFormField(
        key: const ValueKey('password'),
        controller: _password,
        enabled: !busy,
        obscureText: hidden,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        autofillHints: [
          login ? AutofillHints.password : AutofillHints.newPassword
        ],
        onChanged: (_) {
          changed = true;
          autofilled = false;
        },
        onFieldSubmitted: (_) => submit(),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Enter a password.';
          if (!login && (v.runes.length < 15 || v.runes.length > 128)) {
            return 'Use 15 to 128 characters.';
          }
          return null;
        },
        decoration: InputDecoration(
          hintText: login ? 'Enter password' : '15 to 128 characters',
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 21),
          suffixIcon: IconButton(
            tooltip: hidden ? 'Show password' : 'Hide password',
            onPressed: () => setState(() => hidden = !hidden),
            icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 21),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final login = mode == _Mode.login, reset = mode == _Mode.reset;
    final title = login
        ? 'Sign in to Tender Mate'
        : reset
            ? 'Set a new password'
            : 'Forgot password?';
    return Scaffold(
        backgroundColor: Colors.white,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: login
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFD9F4F8),
                      Color(0xFFE9F4DC),
                      Color(0xFFFFF3C4),
                    ],
                    stops: [0.0, 0.5, 1.0],
                  )
                : null,
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, bounds) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: bounds.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 410),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 28),
                        child: Arrival(
                          child: AutofillGroup(
                            onDisposeAction: AutofillContextAction.cancel,
                            child: Form(
                              key: _form,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Center(
                                    child: Container(
                                      width: 58,
                                      height: 58,
                                      decoration: BoxDecoration(
                                        color: sun,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: const Icon(Icons.check_rounded,
                                          size: 38, color: Color(0xff135be4)),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(title,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: ink,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -.55,
                                      )),
                                  if (!login) ...[
                                    const SizedBox(height: 9),
                                    Text(
                                        reset
                                            ? 'Enter your reset code and new password.'
                                            : 'Enter your registered email address.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                            color: muted, fontSize: 14)),
                                  ],
                                  const SizedBox(height: 30),
                                  if (!reset) ...[
                                    label(login ? 'Username' : 'Work email'),
                                    identityField(login),
                                  ],
                                  if (reset) ...[
                                    label('Reset code'),
                                    TextFormField(
                                      key: const ValueKey('reset-code'),
                                      controller: _code,
                                      enabled: !busy,
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                          hintText: 'Paste reset code',
                                          prefixIcon: Icon(Icons.key_rounded)),
                                      validator: (v) => (v ?? '').trim().isEmpty
                                          ? 'Enter your reset code.'
                                          : null,
                                    ),
                                  ],
                                  if (login || reset) ...[
                                    const SizedBox(height: 18),
                                    label(login ? 'Password' : 'New password'),
                                    passwordField(login),
                                  ],
                                  if (login)
                                    Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        if (SavedLogin.available)
                                          InkWell(
                                            onTap: busy
                                                ? null
                                                : () => toggle(!remember),
                                            child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Checkbox(
                                                    value: remember,
                                                    activeColor:
                                                        const Color(0xff135be4),
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    onChanged: busy
                                                        ? null
                                                        : (v) =>
                                                            toggle(v == true),
                                                  ),
                                                  const Text('Remember me',
                                                      style: TextStyle(
                                                          fontSize: 13)),
                                                ]),
                                          ),
                                        TextButton(
                                            onPressed: busy
                                                ? null
                                                : () => change(_Mode.request),
                                            child:
                                                const Text('Forgot password?')),
                                      ],
                                    ),
                                  if (error != null || notice != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(error ?? notice!,
                                            style: TextStyle(
                                              fontSize: 13,
                                              height: 1.45,
                                              color: error != null
                                                  ? Theme.of(context)
                                                      .colorScheme
                                                      .error
                                                  : muted,
                                            )),
                                      ),
                                    ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: busy ? null : submit,
                                    child: busy
                                        ? const SizedBox.square(
                                            dimension: 22,
                                            child: CircularProgressIndicator(
                                                color: ink, strokeWidth: 2.2))
                                        : Text(login
                                            ? 'Sign in'
                                            : reset
                                                ? 'Save new password'
                                                : 'Request reset code'),
                                  ),
                                  if (mode == _Mode.request) ...[
                                    const SizedBox(height: 8),
                                    TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => change(_Mode.reset),
                                        child: const Text(
                                            'I already have a code')),
                                  ],
                                  if (!login)
                                    TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => change(_Mode.login),
                                        child: const Text('Back to sign in')),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ));
  }
}
