import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme.dart';
import '../../../core/supabase_client.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/resend_code_button.dart';

/// Password reset via a recovery code (OtpType.recovery), no deep links:
/// step 1 — enter email, we send a code; step 2 — enter code + new password,
/// we verify the OTP (which creates a session) then update the password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _newPass = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  bool _codeSent = false;

  @override
  void dispose() {
    _email.dispose();
    _otp.dispose();
    _newPass.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_email.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your email.')));
      return;
    }
    setState(() => _loading = true);
    try {
      await supabase.auth.resetPasswordForEmail(_email.text.trim());
      if (mounted) {
        setState(() => _codeSent = true);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Reset code sent! Check your email.'), backgroundColor: AppTheme.primary));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    await supabase.auth.resetPasswordForEmail(_email.text.trim());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('New code sent! Check your email.'), backgroundColor: AppTheme.primary));
    }
  }

  Future<void> _resetPassword() async {
    if (_otp.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter the code from your email.')));
      return;
    }
    if (_newPass.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password must be at least 6 characters.')));
      return;
    }
    setState(() => _loading = true);
    try {
      // Verifying the recovery OTP signs the user in; then we set the new password.
      await supabase.auth.verifyOTP(
        email: _email.text.trim(),
        token: _otp.text.trim(),
        type: OtpType.recovery,
      );
      await supabase.auth.updateUser(UserAttributes(password: _newPass.text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Password updated! You are signed in.'), backgroundColor: AppTheme.primary));
        context.go('/');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 24),
            const Icon(Icons.lock_reset_outlined, size: 48, color: AppTheme.primary),
            const SizedBox(height: 16),
            Text(_codeSent ? 'Enter your code' : 'Forgot your password?',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(_codeSent
                ? 'We sent a code to ${_email.text.trim()}. Enter it below with your new password.'
                : "Enter your email and we'll send you a code to reset your password.",
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey)),
            const SizedBox(height: 32),

            if (!_codeSent) ...[
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _sendCode,
                child: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Send Reset Code'),
              ),
            ] else ...[
              TextFormField(
                controller: _otp,
                keyboardType: TextInputType.number,
                maxLength: 8,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 8),
                decoration: const InputDecoration(hintText: 'Enter code', counterText: ''),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _newPass,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'New Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure))),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _resetPassword,
                child: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Reset Password'),
              ),
              const SizedBox(height: 8),
              Center(child: ResendCodeButton(onResend: _resend)),
            ],
          ]),
        ),
      ),
    );
  }
}
