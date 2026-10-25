import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController(text: 'm.santos@bfp-manila.gov.ph');
  final _password = TextEditingController();
  bool _remember = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await ResponderScope.of(context).signIn(_email.text, _password.text);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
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
                              decoration: const InputDecoration(
                                labelText: 'Password',
                                helperText: 'Demo: any password with 8+ characters',
                              ),
                            ),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _remember,
                              onChanged: (v) => setState(() => _remember = v ?? true),
                              title: Text('Remember me'),
                              controlAffinity: ListTileControlAffinity.leading,
                            ),
                            FilledButton(
                              onPressed: _loading ? null : _submit,
                              child: Text(_loading ? 'Signing in…' : 'Sign in'),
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
