// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  _Mode mode = _Mode.login;
  bool busy = false, hidden = true;
  String? error, notice;
  @override
  void initState() {
    super.initState();
    notice = widget.session.message;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void change(_Mode next, [String? message]) {
    FocusScope.of(context).unfocus();
    final address = _email.value;
    _form.currentState?.reset();
    _email.value = address;
    _password.clear();
    _code.clear();
    setState(() {
      mode = next;
      hidden = true;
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
          await widget.session.login(_email.text, _password.text);
          TextInput.finishAutofillContext();
        case _Mode.request:
          await widget.session.requestReset(_email.text);
          if (mounted) {
            change(
              _Mode.reset,
              'If your account exists, check your email or ask your administrator for a reset code.',
            );
          }
        case _Mode.reset:
          await widget.session.reset(_code.text, _password.text);
          if (mounted) {
            change(
              _Mode.login,
              'Password changed. Sign in with your new password.',
            );
          }
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String label, Widget input) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          input,
        ],
      );

  @override
  Widget build(BuildContext context) {
    final login = mode == _Mode.login, reset = mode == _Mode.reset;
    final title = login
        ? 'Welcome back'
        : reset
            ? 'Set a new password'
            : 'Forgot password?';
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Arrival(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 30),
                      child: AutofillGroup(
                        child: Form(
                          key: _form,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Brand(),
                              const SizedBox(height: 44),
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 31,
                                  height: 1.16,
                                  letterSpacing: -1,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                login
                                    ? 'Sign in to your tender workspace.'
                                    : reset
                                        ? 'Use the code from your email or administrator.'
                                        : 'Enter the email you use for Tender Mate.',
                                style: const TextStyle(
                                  color: muted,
                                  height: 1.45,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 28),
                              if (!reset)
                                field(
                                  'Work email',
                                  TextFormField(
                                    key: const ValueKey('email'),
                                    controller: _email,
                                    enabled: !busy,
                                    autofillHints: const [
                                      AutofillHints.username,
                                      AutofillHints.email,
                                    ],
                                    keyboardType: TextInputType.emailAddress,
                                    autocorrect: false,
                                    textInputAction: login
                                        ? TextInputAction.next
                                        : TextInputAction.done,
                                    onFieldSubmitted:
                                        login ? null : (_) => submit(),
                                    validator: (value) =>
                                        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                                .hasMatch(value?.trim() ?? '')
                                            ? null
                                            : 'Enter a valid work email.',
                                    decoration: const InputDecoration(
                                      hintText: 'name@company.com',
                                      prefixIcon: Icon(
                                        Icons.mail_outline_rounded,
                                        size: 21,
                                      ),
                                    ),
                                  ),
                                ),
                              if (reset)
                                field(
                                  'Reset code',
                                  TextFormField(
                                    controller: _code,
                                    enabled: !busy,
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      hintText: 'Paste reset code',
                                      prefixIcon: Icon(Icons.key_rounded),
                                    ),
                                    validator: (v) => (v ?? '').trim().isEmpty
                                        ? 'Enter your reset code.'
                                        : null,
                                  ),
                                ),
                              if (login || reset) ...[
                                const SizedBox(height: 20),
                                field(
                                  login ? 'Password' : 'New password',
                                  TextFormField(
                                    key: const ValueKey('password'),
                                    controller: _password,
                                    obscureText: hidden,
                                    enabled: !busy,
                                    autofillHints: [
                                      login
                                          ? AutofillHints.password
                                          : AutofillHints.newPassword,
                                    ],
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    onFieldSubmitted: (_) => submit(),
                                    validator: (v) {
                                      if (v == null || v.isEmpty) {
                                        return 'Enter a password.';
                                      }
                                      if (reset &&
                                          (v.runes.length < 15 ||
                                              v.runes.length > 128)) {
                                        return 'Use 15 to 128 characters.';
                                      }
                                      return null;
                                    },
                                    decoration: InputDecoration(
                                      hintText: login
                                          ? 'Enter your password'
                                          : '15 to 128 characters',
                                      prefixIcon: const Icon(
                                        Icons.lock_outline_rounded,
                                        size: 21,
                                      ),
                                      suffixIcon: IconButton(
                                        tooltip: hidden
                                            ? 'Show password'
                                            : 'Hide password',
                                        onPressed: () =>
                                            setState(() => hidden = !hidden),
                                        icon: Icon(
                                          hidden
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 21,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              if (login)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => change(_Mode.request),
                                    child: const Text('Forgot password?'),
                                  ),
                                ),
                              if (error != null || notice != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      error ?? notice!,
                                      style: TextStyle(
                                        height: 1.45,
                                        color: error != null
                                            ? Theme.of(context)
                                                .colorScheme
                                                .error
                                            : muted,
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: busy ? null : submit,
                                child: busy
                                    ? const SizedBox.square(
                                        dimension: 21,
                                        child: CircularProgressIndicator(
                                          color: ink,
                                          strokeWidth: 2.2,
                                        ),
                                      )
                                    : Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              login
                                                  ? 'Sign in'
                                                  : reset
                                                      ? 'Save new password'
                                                      : 'Request reset code',
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                              ),
                              if (mode == _Mode.request)
                                TextButton(
                                  onPressed:
                                      busy ? null : () => change(_Mode.reset),
                                  child: const Text('I already have a code'),
                                ),
                              if (!login)
                                TextButton(
                                  onPressed:
                                      busy ? null : () => change(_Mode.login),
                                  child: const Text('Back to sign in'),
                                ),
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
    );
  }
}
