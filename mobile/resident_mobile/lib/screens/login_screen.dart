import 'package:flutter/material.dart';

import '../fw_screen.dart';

import '../constants.dart';
import '../state/resident_app_state.dart';
import '../utils/form_field_errors.dart';
import '../utils/user_facing_error.dart';
import '../widgets/password_requirements_list.dart';
import '../widgets/wait_splash.dart';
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
  bool _showPassword = false;
  String? _error;
  String? _emailFieldError;
  String? _passwordFieldError;
  String? _resetNewError;
  String? _resetConfirmError;
  _ResetStep _resetStep = _ResetStep.closed;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _resetNew.dispose();
    _resetConfirm.dispose();
    super.dispose();
  }

  bool get _emailLooksValid => _email.text.trim().contains('@');

  Future<void> _submit() async {
    final emailErr = loginEmailError(_email.text);
    final passwordErr = loginPasswordError(_password.text);
    setState(() {
      _emailFieldError = emailErr;
      _passwordFieldError = passwordErr;
      _error = null;
    });
    if (emailErr != null || passwordErr != null) return;
    try {
      await runWithWaitSplash(
        context: context,
        status: 'Signing in…',
        action: () => ResidentScope.of(context).signInVerified(_email.text, _password.text),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = userFacingMessage(error: e, context: UserFacingContext.login));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: Fw69Colors.neutralActive,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24.w, 32.h, 24.w, 40.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Fw69Colors.neutralOnDark,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: const Icon(Icons.local_fire_department, color: Fw69Colors.primary),
                            ),
                            SizedBox(width: 12.w),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('FireWatch 69', style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 18.sp, fontWeight: FontWeight.w800)),
                                Text('Barangay 69 · Tondo, Manila', style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 11.sp)),
                              ],
                            ),
                          ],
                        ),
                        SizedBox(height: 32.h),
                        Text(
                          'Fire Incident Reporting',
                          style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 30.sp, fontWeight: FontWeight.w800, height: 1.1),
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          'Report a fire in seconds and follow permitted status updates until it is resolved.',
                          style: TextStyle(color: Fw69Colors.neutralOnDark, height: 1.4),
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
                                Text('Email or username', style: TextStyle(fontWeight: FontWeight.w600)),
                                SizedBox(height: 8.h),
                                TextField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.mail_outline),
                                    errorText: _emailFieldError,
                                  ),
                                ),
                                if (_emailLooksValid) ...[
                                  SizedBox(height: 8.h),
                                  Text(
                                    'Registered resident email',
                                    style: TextStyle(color: Fw69Colors.neutralTextMuted, fontSize: 12.sp, fontWeight: FontWeight.w600),
                                  ),
                                ],
                                SizedBox(height: 16.h),
                                Row(
                                  children: [
                                    Expanded(child: Text('Password', style: TextStyle(fontWeight: FontWeight.w600))),
                                    TextButton(
                                      onPressed: () => setState(() => _resetStep = _ResetStep.request),
                                      child: Text('Forgot password?'),
                                    ),
                                  ],
                                ),
                                TextField(
                                  controller: _password,
                                  obscureText: !_showPassword,
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    errorText: _passwordFieldError,
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(() => _showPassword = !_showPassword),
                                      icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                                    ),
                                  ),
                                ),
                                if (_error != null) ...[
                                  SizedBox(height: 12.h),
                                  Text(_error!, style: TextStyle(color: Fw69Colors.alertCriticalText)),
                                ],
                                SizedBox(height: 16.h),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Fw69Colors.neutralActive,
                                    minimumSize: Size.fromHeight(52.h),
                                  ),
                                  onPressed: _submit,
                                  child: const Text('Log in'),
                                ),
                                SizedBox(height: 20.h),
                                Row(
                                  children: [
                                    Expanded(child: Divider()),
                                    Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('or')),
                                    Expanded(child: Divider()),
                                  ],
                                ),
                                SizedBox(height: 16.h),
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
                                    );
                                  },
                                  child: Text('Create a resident account'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _confirmGuest(app),
                                  icon: const Icon(Icons.person_outline),
                                  label: Text('Continue as Guest'),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: Size.fromHeight(52.h),
                                    foregroundColor: Fw69Colors.neutralText,
                                    side: const BorderSide(color: Fw69Colors.neutralActive, width: 2),
                                  ),
                                ),
                                SizedBox(height: 12.h),
                                Text(
                                  'Report a fire without an account. Guests only need a name and mobile number.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Fw69Colors.neutralTextMuted),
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
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(24.w),
                    child: Material(
                      borderRadius: BorderRadius.circular(12.r),
                      color: Fw69Colors.neutralSurface,
                      child: Padding(
                        padding: EdgeInsets.all(24.w),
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

  Future<void> _confirmGuest(ResidentAppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Continue as guest?'),
        content: const Text(
          'You can report a fire without an account. Guests have limited history and cannot save a profile.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await runWithWaitSplash(
          context: context,
          status: 'Signing in…',
          action: () async {
            await app.signInGuest();
          },
        );
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = userFacingMessage(error: e, context: UserFacingContext.login));
      }
    }
  }

  Widget _buildResetRequest() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Reset your password', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
        SizedBox(height: 8.h),
        Text('If an account exists for ${_email.text.isEmpty ? 'your email' : _email.text}, we will send password reset instructions. If you see a fire now, you can still report as a guest.'),
        SizedBox(height: 16.h),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Fw69Colors.neutralActive),
          onPressed: () => setState(() => _resetStep = _ResetStep.setPassword),
          child: Text('Continue'),
        ),
        TextButton(onPressed: () => setState(() => _resetStep = _ResetStep.closed), child: Text('Cancel')),
      ],
    );
  }

  Widget _buildResetSetPassword() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Choose a new password', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
        SizedBox(height: 12.h),
        TextField(
          controller: _resetNew,
          obscureText: true,
          decoration: InputDecoration(labelText: 'New password', errorText: _resetNewError),
          onChanged: (_) => setState(() {}),
        ),
        PasswordRequirementsList(password: _resetNew.text, confirmPassword: _resetConfirm.text),
        SizedBox(height: 8.h),
        TextField(
          controller: _resetConfirm,
          obscureText: true,
          decoration: InputDecoration(labelText: 'Confirm new password', errorText: _resetConfirmError),
          onChanged: (_) => setState(() {}),
        ),
        SizedBox(height: 16.h),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Fw69Colors.neutralActive),
          onPressed: () {
            final pwErr = passwordPolicyError(_resetNew.text);
            final confirmErr = confirmPasswordError(_resetNew.text, _resetConfirm.text);
            setState(() {
              _resetNewError = pwErr;
              _resetConfirmError = confirmErr;
            });
            if (pwErr != null || confirmErr != null) return;
            setState(() {
              _resetStep = _ResetStep.closed;
              _resetNew.clear();
              _resetConfirm.clear();
              _resetNewError = null;
              _resetConfirmError = null;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Password updated')),
            );
          },
          child: Text('Save new password'),
        ),
        TextButton(onPressed: () => setState(() => _resetStep = _ResetStep.closed), child: Text('Cancel')),
      ],
    );
  }
}
