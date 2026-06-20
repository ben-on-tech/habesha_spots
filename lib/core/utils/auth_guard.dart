import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../supabase_client.dart';
import '../../app/theme.dart';

/// Returns true if a user is signed in. If not (a guest), shows a friendly
/// "sign in to continue" bottom sheet and returns false — call sites should
/// `return` when it's false.
///
/// This powers the "browse freely, sign in only when you act" model: guests can
/// explore everything, and personal actions (save, RSVP, review, claim, report,
/// post) call this first.
bool ensureSignedIn(BuildContext context, {required String action}) {
  if (supabase.auth.currentUser != null) return true;
  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.lock_outline, color: AppTheme.primary, size: 40),
        const SizedBox(height: 12),
        Text('Sign in to $action',
          style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Create a free account or sign in to continue. Browsing stays free.',
          style: TextStyle(color: Colors.grey.shade600)),
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: ElevatedButton(
          onPressed: () { Navigator.pop(ctx); ctx.push('/auth/login'); },
          child: const Text('Sign In'),
        )),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: OutlinedButton(
          onPressed: () { Navigator.pop(ctx); ctx.push('/auth/register'); },
          child: const Text('Create Account'),
        )),
      ]),
    ),
  );
  return false;
}
