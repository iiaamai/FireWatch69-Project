import 'package:flutter/material.dart';

import '../constants.dart';
import '../fw_screen.dart';
import '../state/resident_app_state.dart';
import '../utils/form_field_errors.dart';
import '../utils/user_facing_error.dart';
import '../widgets/password_requirements_list.dart';
import '../widgets/firewatch_logo_mark.dart';
import '../widgets/wait_splash.dart';
import '../widgets/location_picker.dart';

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
    super.dispose();
  }

  Future<void> _submitRegister() async {
    final nameErr = requiredText(_regName.text, 'Enter your full name.');
    final emailErr = emailError(_regEmail.text);
    final phoneErr = optionalPhoneError(_regPhone.text);
    final passwordErr = passwordPolicyError(_regPassword.text);
    final confirmErr = confirmPasswordError(
      _regPassword.text,
      _regConfirm.text,
    );
    setState(() {
      _registerError = null;
      _nameError = nameErr;
      _emailError = emailErr;
      _phoneError = phoneErr;
      _passwordError = passwordErr;
      _confirmError = confirmErr;
    });
    if (nameErr != null ||
        emailErr != null ||
        phoneErr != null ||
        passwordErr != null ||
        confirmErr != null) {
      return;
    }
    try {
      await runWithWaitSplash(
        context: context,
        status: 'Creating account…',
        action: () => ResidentScope.of(context).registerResident(
          fullName: _regName.text,
          email: _regEmail.text,
          password: _regPassword.text,
          phoneNumber: _regPhone.text,
          homeAddress: _regAddress.text.trim(),
        ),
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Account created'),
          content: const Text('You can sign in with your new account.'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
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
                        FirewatchLogoMark(
                          size: 44,
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        SizedBox(width: 12.w),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FireWatch 69',
                              style: TextStyle(
                                color: Fw69Colors.neutralOnDark,
                                fontSize: 18.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Barangay 69 · Tondo, Manila',
                              style: TextStyle(
                                color: Fw69Colors.neutralOnDark,
                                fontSize: 11.sp,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: 32.h),
                    Text(
                      'Fire Incident Reporting',
                      style: TextStyle(
                        color: Fw69Colors.neutralOnDark,
                        fontSize: 30.sp,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Create a resident account to report fires and follow permitted status updates.',
                      style: TextStyle(
                        color: Fw69Colors.neutralOnDark,
                        height: 1.4,
                      ),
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
                            Text(
                              'Create resident account',
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            const Text(
                              'You can sign in and report as a registered resident after your account is created.',
                            ),
                            SizedBox(height: 12.h),
                            TextField(
                              controller: _regName,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Full name',
                                errorText: _nameError,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regEmail,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Email',
                                errorText: _emailError,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regPhone,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: 'Phone number',
                                errorText: _phoneError,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regAddress,
                              decoration: const InputDecoration(
                                labelText: 'Home address',
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final picked =
                                    await FireWatchLocationPicker.open(
                                      context,
                                      address: _regAddress.text,
                                    );
                                if (picked != null && mounted)
                                  setState(
                                    () => _regAddress.text = picked.address,
                                  );
                              },
                              icon: const Icon(
                                Icons.edit_location_alt_outlined,
                              ),
                              label: const Text('Pick address on map'),
                            ),
                            SizedBox(height: 14.h),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regPassword,
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                errorText: _passwordError,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            PasswordRequirementsList(
                              password: _regPassword.text,
                              confirmPassword: _regConfirm.text,
                            ),
                            SizedBox(height: 8.h),
                            TextField(
                              controller: _regConfirm,
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'Confirm password',
                                errorText: _confirmError,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            if (_registerError != null) ...[
                              SizedBox(height: 12.h),
                              Text(
                                _registerError!,
                                style: TextStyle(
                                  color: Fw69Colors.alertCriticalText,
                                ),
                              ),
                            ],
                            SizedBox(height: 16.h),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Fw69Colors.neutralActive,
                                minimumSize: Size.fromHeight(52.h),
                              ),
                              onPressed: _submitRegister,
                              child: const Text('Create account'),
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
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Fw69Colors.neutralTextMuted,
                    ),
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
