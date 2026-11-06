import 'package:flutter/material.dart';

import '../app.dart';
import '../constants.dart';
import '../fw_screen.dart';
import '../password_policy.dart';
import '../utils/user_facing_error.dart';
import '../widgets/password_requirements_list.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _regName = TextEditingController();
  final _regEmail = TextEditingController();
  final _regPassword = TextEditingController();
  final _regConfirm = TextEditingController();
  final _regPhone = TextEditingController();
  final _regAddress = TextEditingController();
  final _regDepartment = TextEditingController();
  bool _loading = false;
  String? _registerError;

  @override
  void dispose() {
    _regName.dispose();
    _regEmail.dispose();
    _regPassword.dispose();
    _regConfirm.dispose();
    _regPhone.dispose();
    _regAddress.dispose();
    _regDepartment.dispose();
    super.dispose();
  }

  bool get _registerReady =>
      _regName.text.trim().isNotEmpty &&
      _regEmail.text.contains('@') &&
      passwordFormReady(_regPassword.text, confirmPassword: _regConfirm.text, requireConfirm: true);

  Future<void> _submitRegister() async {
    if (!_registerReady) return;
    setState(() {
      _registerError = null;
      _loading = true;
    });
    try {
      final pending = await ResponderScope.of(context).registerResponder(
        fullName: _regName.text,
        email: _regEmail.text,
        password: _regPassword.text,
        phoneNumber: _regPhone.text,
        homeAddress: _regAddress.text,
        departmentOrTeam: _regDepartment.text,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(pending ? 'Account pending activation' : 'Account created'),
          content: Text(
            pending
                ? 'A system admin must activate your responder account before you can sign in.'
                : 'You can sign in with your new account.',
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _registerError = userFacingMessage(error: e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      body: Column(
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
                      'Create a responder account. An admin must activate it before you can sign in.',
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
                            Text('Create responder account', style: Theme.of(context).textTheme.headlineSmall),
                            SizedBox(height: 4.h),
                            const Text('Your account stays pending until a system admin activates it.'),
                            SizedBox(height: 16.h),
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
                              controller: _regDepartment,
                              decoration: const InputDecoration(labelText: 'Department'),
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
                              onPressed: _loading || !_registerReady ? null : _submitRegister,
                              child: Text(_loading ? 'Submitting…' : 'Submit for activation'),
                            ),
                            TextButton(
                              onPressed: _loading ? null : () => Navigator.pop(context),
                              child: const Text('Back to sign in'),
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
    );
  }
}
