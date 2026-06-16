import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme.dart';
import '../../../core/supabase_client.dart';

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key});
  @override State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final _phone = TextEditingController();
  final _otp   = TextEditingController();
  bool _loading = false;
  bool _otpSent = false;

  Future<void> _sendOtp() async {
    if (_phone.text.trim().isEmpty) return;
    setState(() => _loading = true);
    try {
      // Format: +2519XXXXXXXX for Ethiopia
      final phone = _phone.text.trim().startsWith('+')
        ? _phone.text.trim()
        : '+251${_phone.text.trim()}';
      await supabase.auth.signInWithOtp(phone: phone);
      setState(() => _otpSent = true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('OTP sent to your phone!'), backgroundColor: AppTheme.primary));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (_otp.text.trim().isEmpty) return;
    setState(() => _loading = true);
    try {
      final phone = _phone.text.trim().startsWith('+')
        ? _phone.text.trim()
        : '+251${_phone.text.trim()}';
      await supabase.auth.verifyOTP(
        phone: phone,
        token: _otp.text.trim(),
        type: OtpType.sms,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phone Sign In')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 24),
            const Icon(Icons.phone_android, size: 48, color: AppTheme.primary),
            const SizedBox(height: 16),
            Text(_otpSent ? 'Enter the code' : 'Enter your phone number',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              _otpSent
                ? 'We sent a 6-digit code to ${_phone.text}'
                : 'We will send you a one-time verification code',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey)),
            const SizedBox(height: 32),

            if (!_otpSent) ...[
              // Phone input
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).inputDecorationTheme.fillColor,
                    borderRadius: BorderRadius.circular(12)),
                  child: const Text('+251', style: TextStyle(fontWeight: FontWeight.w600))),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: '9XXXXXXXX'),
                )),
              ]),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _sendOtp,
                child: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Send OTP'),
              ),
            ] else ...[
              // OTP input
              TextFormField(
                controller: _otp,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 12),
                decoration: const InputDecoration(hintText: '------', counterText: ''),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _verifyOtp,
                child: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Verify Code'),
              ),
              const SizedBox(height: 16),
              Center(child: TextButton(
                onPressed: _loading ? null : () => setState(() { _otpSent = false; _otp.clear(); }),
                child: const Text('Change phone number'),
              )),
              Center(child: TextButton(
                onPressed: _loading ? null : _sendOtp,
                child: const Text('Resend code'),
              )),
            ],
          ]),
        ),
      ),
    );
  }
}