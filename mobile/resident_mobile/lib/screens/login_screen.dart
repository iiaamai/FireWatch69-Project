import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../constants.dart';
import '../password_policy.dart';
import '../state/resident_app_state.dart';
import '../utils/user_facing_error.dart';
import '../widgets/password_requirements_list.dart';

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
  final _regName = TextEditingController();
  final _regEmail = TextEditingController();
  final _regPassword = TextEditingController();
  final _regConfirm = TextEditingController();
  final _regPhone = TextEditingController();
  final _regAddress = TextEditingController();
  bool _showPassword = false;
  bool _loading = false;
  bool _registerOpen = false;
  String? _error;
  String? _registerError;
  _ResetStep _resetStep = _ResetStep.closed;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _resetNew.dispose();
    _resetConfirm.dispose();
    _regName.dispose();
    _regEmail.dispose();
    _regPassword.dispose();
    _regConfirm.dispose();
    _regPhone.dispose();
    _regAddress.dispose();
    super.dispose();
  }

  bool get _resetReady => passwordFormReady(_resetNew.text, confirmPassword: _resetConfirm.text, requireConfirm: true);

  bool get _registerReady =>
      _regName.text.trim().isNotEmpty &&
      _regEmail.text.contains('@') &&
      passwordFormReady(_regPassword.text, confirmPassword: _regConfirm.text, requireConfirm: true);

  bool get _emailLooksValid {
    final v = _email.text.trim();
    return v.contains('@') || v.length >= 3;
  }

  Future<void> _submit() async {
    if (!_emailLooksValid) {
      setState(() => _error = 'Enter your email or username.');
      return;
    }
    if (_password.text.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters.');
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await ResidentScope.of(context).signInVerified(_email.text, _password.text);
    } catch (e) {
      setState(() => _error = userFacingMessage(error: e, context: UserFacingContext.login));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    return Scaffold(
      backgroundColor: Fw69Colors.neutralActive,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
            Padding(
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
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Fw69Colors.neutralSurface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                ),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(24.w, 28.h, 24.w, 24.h),
                  children: [
                    Text('Email or username', style: TextStyle(fontWeight: FontWeight.w600)),
                    SizedBox(height: 8.h),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.mail_outline),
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
                      onPressed: _loading ? null : _submit,
                      child: Text(_loading ? 'Signing in…' : 'Log in'),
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
                      onPressed: () => setState(() {
                        _registerOpen = true;
                        _registerError = null;
                      }),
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
                    SizedBox(height: 24.h),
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
          ),
          if (_registerOpen)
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
                        child: _buildRegisterForm(),
                      ),
                    ),
                  ),
                ),
              ),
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
    if (ok == true && mounted) app.signInGuest();
  }

  Future<void> _submitRegister() async {
    if (!_registerReady) return;
    setState(() {
      _registerError = null;
      _loading = true;
    });
    try {
      await ResidentScope.of(context).registerResident(
        fullName: _regName.text,
        email: _regEmail.text,
        password: _regPassword.text,
        phoneNumber: _regPhone.text,
        homeAddress: _regAddress.text,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _registerError = userFacingMessage(error: e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildRegisterForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Create resident account', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
        SizedBox(height: 8.h),
        Text('You can sign in and report as a registered resident right away.'),
        SizedBox(height: 12.h),
        TextField(
          controller: _regName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name'),
          onChanged: (_) => setState(() {}),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: _regEmail,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
          onChanged: (_) => setState(() {}),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: _regPhone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone number'),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: _regAddress,
          decoration: const InputDecoration(labelText: 'Home address'),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: _regPassword,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password'),
          onChanged: (_) => setState(() {}),
        ),
        PasswordRequirementsList(password: _regPassword.text, confirmPassword: _regConfirm.text),
        SizedBox(height: 8.h),
        TextField(
          controller: _regConfirm,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Confirm password'),
          onChanged: (_) => setState(() {}),
        ),
        if (_registerError != null) ...[
          SizedBox(height: 12.h),
          Text(_registerError!, style: TextStyle(color: Fw69Colors.alertCriticalText)),
        ],
        SizedBox(height: 16.h),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Fw69Colors.neutralActive),
          onPressed: _loading || !_registerReady ? null : _submitRegister,
          child: Text(_loading ? 'Creating account…' : 'Create account'),
        ),
        TextButton(
          onPressed: _loading ? null : () => setState(() => _registerOpen = false),
          child: const Text('Back to sign in'),
        ),
      ],
    );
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
          style: FilledButton.styleFrom(backgroundColor: Fw69Colors.neutralActive),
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
        TextButton(onPressed: () => setState(() => _resetStep = _ResetStep.closed), child: Text('Cancel')),
      ],
    );
  }
}
