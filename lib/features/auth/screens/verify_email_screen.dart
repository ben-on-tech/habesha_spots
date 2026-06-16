import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme.dart';
import '../../../core/supabase_client.dart';

/// Email confirmation via a 6-digit code (OtpType.signup). Shown after signup,
/// or when an unconfirmed user tries to log in. On success the user has a
/// session and continues to role selection.
class VerifyEmailScreen extends StatefulWidget {
  final String email;
  const VerifyEmailScreen({super.key, required this.email});
  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _otp = TextEditingController();
  bool _loading = false;
  bool _resending = false;

  Future<void> _verify() async {
    if (_otp.text.trim().isEmpty) return;
    setState(() => _loading = true);
    try {
      await supabase.auth.verifyOTP(
        email: widget.email,
        token: _otp.text.trim(),
        type: OtpType.signup,
      );
      if (mounted) context.go('/auth/role');
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await supabase.auth.resend(type: OtpType.signup, email: widget.email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('New code sent! Check your email.'), backgroundColor: AppTheme.primary));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Email')),
      body: SafeArea(
        // Scrollable so the on-screen keyboard never overflows the column.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 24),
            const Icon(Icons.mark_email_unread_outlined, size: 48, color: AppTheme.primary),
            const SizedBox(height: 16),
            Text('Check your email',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('We sent a verification code to ${widget.email}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey)),
            const SizedBox(height: 32),
            TextFormField(
              controller: _otp,
              keyboardType: TextInputType.number,
              maxLength: 8,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 8),
              decoration: const InputDecoration(hintText: 'Enter code', counterText: ''),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loading ? null : _verify,
              child: _loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Verify Email'),
            ),
            const SizedBox(height: 16),
            Center(child: TextButton(
              onPressed: _resending ? null : _resend,
              child: Text(_resending ? 'Sending…' : "Didn't get it? Resend code"),
            )),
          ]),
        ),
      ),
    );
  }
}
