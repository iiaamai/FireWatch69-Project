import 'package:flutter/material.dart';

import '../fw_screen.dart';

import '../app.dart';
import '../constants.dart';
import '../password_policy.dart';
import '../utils/user_facing_error.dart';
import '../widgets/password_requirements_list.dart';
import 'register_screen.dart';

enum _ResetStep { closed, request, setPassword }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _resetNew = TextEditingController();
  final _resetConfirm = TextEditingController();
  bool _remember = true;
  bool _loading = false;
  String? _error;
  _ResetStep _resetStep = _ResetStep.closed;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _resetNew.dispose();
    _resetConfirm.dispose();
    super.dispose();
  }

  bool get _resetReady => passwordFormReady(_resetNew.text, confirmPassword: _resetConfirm.text, requireConfirm: true);

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await ResponderScope.of(context).signIn(_email.text, _password.text);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = userFacingMessage(error: e, context: UserFacingContext.login));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          ColoredBox(
            color: Fw69Colors.neutralText,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(24.w, 32.h, 24.w, 40.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FireWatch 69',
                      style: TextStyle(color: Colors.white, fontSize: 20.sp, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'RESPONDER',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.sp, letterSpacing: 1.2),
                    ),
                    SizedBox(height: 28.h),
                    Text(
                      'Fire incident response',
                      style: TextStyle(color: Colors.white, fontSize: 32.sp, fontWeight: FontWeight.w800, height: 1.05),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Assigned incidents, navigation, and team status for Barangay 69, Tondo, Manila.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8), height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ColoredBox(
              color: Fw69Colors.neutralBg,
              child: ListView(
                clipBehavior: Clip.none,
                padding: EdgeInsets.fromLTRB(16.w, 0.h, 16.w, 24.h),
                children: [
                  Transform.translate(
                    offset: const Offset(0, -24),
                    child: Card(
                      child: Padding(
                        padding: EdgeInsets.all(20.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Sign in', style: Theme.of(context).textTheme.headlineSmall),
                            SizedBox(height: 4.h),
                            Text('Use your official FireWatch responder account.'),
                            if (_error != null) ...[
                              SizedBox(height: 12.h),
                              Text(_error!, style: TextStyle(color: Fw69Colors.alertCriticalText)),
                            ],
                            SizedBox(height: 16.h),
                            TextField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(labelText: 'Email or username'),
                            ),
                            SizedBox(height: 12.h),
                            TextField(
                              controller: _password,
                              obscureText: true,
                              decoration: const InputDecoration(labelText: 'Password'),
                            ),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _remember,
                              onChanged: (v) => setState(() => _remember = v ?? true),
                              title: Text('Remember me'),
                              controlAffinity: ListTileControlAffinity.leading,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => setState(() => _resetStep = _ResetStep.request),
                                child: Text('Forgot password?'),
                              ),
                            ),
                            FilledButton(
                              onPressed: _loading ? null : _submit,
                              child: Text(_loading ? 'Signing in…' : 'Sign in'),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
                                );
                              },
                              child: const Text('Create a responder account'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    'Barangay 69 · Tondo, Manila',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                  ),
                ],
              ),
            ),
          ),
            ],
          ),
          if (_resetStep != _ResetStep.closed)
            Positioned.fill(
              child: Material(
                color: Colors.black54,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Material(
                      borderRadius: BorderRadius.circular(12.r),
                      child: Padding(
                        padding: EdgeInsets.all(20.w),
                        child: _resetStep == _ResetStep.request ? _buildResetRequest() : _buildResetSetPassword(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResetRequest() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Reset password', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700)),
        SizedBox(height: 8.h),
        Text('If an account exists for ${_email.text.isEmpty ? 'your email' : _email.text}, we will send password reset instructions.'),
        SizedBox(height: 16.h),
        FilledButton(
          onPressed: () => setState(() => _resetStep = _ResetStep.setPassword),
          child: Text('Continue'),
        ),
        TextButton(
          onPressed: () => setState(() => _resetStep = _ResetStep.closed),
          child: Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildResetSetPassword() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Choose a new password', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700)),
        SizedBox(height: 12.h),
        TextField(
          controller: _resetNew,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New password'),
          onChanged: (_) => setState(() {}),
        ),
        PasswordRequirementsList(password: _resetNew.text, confirmPassword: _resetConfirm.text),
        SizedBox(height: 8.h),
        TextField(
          controller: _resetConfirm,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Confirm new password'),
          onChanged: (_) => setState(() {}),
        ),
        SizedBox(height: 16.h),
        FilledButton(
          onPressed: _resetReady
              ? () {
                  setState(() {
                    _resetStep = _ResetStep.closed;
                    _resetNew.clear();
                    _resetConfirm.clear();
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Password updated')),
                  );
                }
              : null,
          child: Text('Save new password'),
        ),
        TextButton(
          onPressed: () => setState(() => _resetStep = _ResetStep.closed),
          child: Text('Cancel'),
        ),
      ],
    );
  }
}
