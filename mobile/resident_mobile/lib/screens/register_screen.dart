import 'package:flutter/material.dart';

import '../constants.dart';
import '../fw_screen.dart';
import '../password_policy.dart';
import '../state/resident_app_state.dart';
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
      await ResidentScope.of(context).registerResident(
        fullName: _regName.text,
        email: _regEmail.text,
        password: _regPassword.text,
        phoneNumber: _regPhone.text,
        homeAddress: _regAddress.text,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Account created'),
          content: const Text('You can sign in with your new account.'),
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
      backgroundColor: Fw69Colors.neutralActive,
      body: SafeArea(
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
                    'Create a resident account to report fires and follow permitted status updates.',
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
                    Text('Create resident account', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8.h),
                    const Text('You can sign in and report as a registered resident after your account is created.'),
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
                      style: FilledButton.styleFrom(
                        backgroundColor: Fw69Colors.neutralActive,
                        minimumSize: Size.fromHeight(52.h),
                      ),
                      onPressed: _loading || !_registerReady ? null : _submitRegister,
                      child: Text(_loading ? 'Creating account…' : 'Create account'),
                    ),
                    TextButton(
                      onPressed: _loading ? null : () => Navigator.pop(context),
                      child: const Text('Back to sign in'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
