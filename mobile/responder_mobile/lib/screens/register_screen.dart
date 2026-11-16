import 'package:flutter/material.dart';

import '../app.dart';
import '../constants.dart';
import '../fw_screen.dart';
import '../utils/form_field_errors.dart';
import '../utils/user_facing_error.dart';
import '../widgets/password_requirements_list.dart';
import '../widgets/firewatch_logo_mark.dart';
import '../widgets/wait_splash.dart';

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
  String? _registerError;
  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _passwordError;
  String? _confirmError;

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

  Future<void> _submitRegister() async {
    final nameErr = requiredText(_regName.text, 'Enter your full name.');
    final emailErr = emailError(_regEmail.text);
    final phoneErr = optionalPhoneError(_regPhone.text);
    final passwordErr = passwordPolicyError(_regPassword.text);
    final confirmErr = confirmPasswordError(_regPassword.text, _regConfirm.text);
    setState(() {
      _registerError = null;
      _nameError = nameErr;
      _emailError = emailErr;
      _phoneError = phoneErr;
      _passwordError = passwordErr;
      _confirmError = confirmErr;
    });
    if (nameErr != null || emailErr != null || phoneErr != null || passwordErr != null || confirmErr != null) {
      return;
    }
    try {
      final pending = await runWithWaitSplash(
        context: context,
        status: 'Creating account…',
        action: () => ResponderScope.of(context).registerResponder(
          fullName: _regName.text,
          email: _regEmail.text,
          password: _regPassword.text,
          phoneNumber: _regPhone.text,
          homeAddress: _regAddress.text,
          departmentOrTeam: _regDepartment.text,
        ),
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
                    Row(
                      children: [
                        FirewatchLogoMark(size: 44, borderRadius: BorderRadius.circular(12.r)),
                        SizedBox(width: 12.w),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FireWatch 69',
                              style: TextStyle(color: Colors.white, fontSize: 20.sp, fontWeight: FontWeight.w800),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              'RESPONDER',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 11.sp,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ],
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
                              decoration: InputDecoration(labelText: 'Full name', errorText: _nameError),
                              onChanged: (_) => setState(() {}),
                            ),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regEmail,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(labelText: 'Email', errorText: _emailError),
                              onChanged: (_) => setState(() {}),
                            ),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regPhone,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(labelText: 'Phone number', errorText: _phoneError),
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
                              decoration: InputDecoration(labelText: 'Password', errorText: _passwordError),
                              onChanged: (_) => setState(() {}),
                            ),
                            PasswordRequirementsList(password: _regPassword.text, confirmPassword: _regConfirm.text),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regConfirm,
                              obscureText: true,
                              decoration: InputDecoration(labelText: 'Confirm password', errorText: _confirmError),
                              onChanged: (_) => setState(() {}),
                            ),
                            if (_registerError != null) ...[
                              SizedBox(height: 12.h),
                              Text(_registerError!, style: TextStyle(color: Fw69Colors.alertCriticalText)),
                            ],
                            SizedBox(height: 16.h),
                            FilledButton(
                              onPressed: _submitRegister,
                              child: const Text('Submit for activation'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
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
