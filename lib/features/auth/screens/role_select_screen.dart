import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/supabase_client.dart';
class RoleSelectScreen extends StatefulWidget {
  const RoleSelectScreen({super.key});
  @override
  State<RoleSelectScreen> createState() => _RoleSelectScreenState();
}

class _RoleSelectScreenState extends State<RoleSelectScreen> {
  String _selected = 'user';
  bool _loading = false;

  final _roles = [
    {'value': 'user',           'label': 'Explorer',       'desc': 'Browse places & events, write reviews', 'icon': Icons.explore},
    {'value': 'business_owner', 'label': 'Business Owner',  'desc': 'List & manage your business',          'icon': Icons.store},
    {'value': 'organizer',      'label': 'Event Organizer', 'desc': 'Post and manage events',               'icon': Icons.event},
  ];

  Future<void> _save() async {
  // No session means the email isn't confirmed yet (or it expired). Don't
  // dereference a null user — send them back to sign in to verify first.
  final user = supabase.auth.currentUser;
  if (user == null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Please confirm your email, then sign in to continue.'),
      backgroundColor: Colors.orange));
    context.go('/auth/login');
    return;
  }
  setState(() => _loading = true);
  try {
    // Wait for the trigger to create the profile row
    await Future.delayed(const Duration(milliseconds: 800));
    final uid = user.id;
    await supabase.from('profiles')
        .upsert({'id': uid, 'role': _selected}, onConflict: 'id');
    if (mounted) context.go('/');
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
      body: SafeArea(
        // Wrapping in SingleChildScrollView fixes the overflow
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Text('How will you use\nDSpot?', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('You can change this later in settings.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey)),
              const SizedBox(height: 32),
              ..._roles.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GestureDetector(
                  onTap: () => setState(() => _selected = r['value'] as String),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _selected == r['value'] ? AppTheme.primary.withValues(alpha: 0.1) : Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _selected == r['value'] ? AppTheme.primary : Colors.transparent, width: 2),
                    ),
                    child: Row(children: [
                      Container(width: 48, height: 48,
                        decoration: BoxDecoration(color: _selected == r['value'] ? AppTheme.primary : Colors.grey.shade200, borderRadius: BorderRadius.circular(12)),
                        child: Icon(r['icon'] as IconData, color: _selected == r['value'] ? Colors.white : Colors.grey)),
                      const SizedBox(width: 16),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r['label'] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(height: 4),
                        Text(r['desc'] as String, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                      ])),
                      if (_selected == r['value']) const Icon(Icons.check_circle, color: AppTheme.primary),
                    ]),
                  ),
                ),
              )),
              // Replaced Spacer() with a fixed SizedBox to prevent overflow
              const SizedBox(height: 40), 
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _save,
                  child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : const Text('Continue'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}