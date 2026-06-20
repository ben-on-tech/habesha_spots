import 'dart:async';
import 'package:flutter/material.dart';

/// A "Resend code" text button with an honest, client-controlled cooldown so
/// users can't spam the email endpoint (which hits Supabase's rate limit).
/// Starts on a cooldown immediately (a code was just sent when this appears).
class ResendCodeButton extends StatefulWidget {
  final Future<void> Function() onResend;
  final int cooldownSeconds;
  const ResendCodeButton({super.key, required this.onResend, this.cooldownSeconds = 45});

  @override
  State<ResendCodeButton> createState() => _ResendCodeButtonState();
}

class _ResendCodeButtonState extends State<ResendCodeButton> {
  Timer? _timer;
  int _remaining = 0;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    setState(() => _remaining = widget.cooldownSeconds);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _remaining--);
      if (_remaining <= 0) t.cancel();
    });
  }

  Future<void> _onTap() async {
    if (_remaining > 0 || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.onResend();
      if (mounted) _startCooldown();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = _sending
        ? 'Sending…'
        : _remaining > 0
            ? 'Resend code in ${_remaining}s'
            : "Didn't get it? Resend code";
    return TextButton(
      onPressed: (_remaining > 0 || _sending) ? null : _onTap,
      child: Text(label),
    );
  }
}
