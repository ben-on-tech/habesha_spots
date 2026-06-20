import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/rsvp_repository.dart';
import '../utils/notification_service.dart';
import '../utils/auth_guard.dart';
import '../../app/theme.dart';

/// Full-width "I'm Going" toggle for an event. Mirrors the optimistic-update
/// pattern of BookmarkButton, and schedules/cancels an on-device reminder
/// (~3h before start) as the user RSVPs.
class GoingButton extends ConsumerStatefulWidget {
  final String eventId;
  final String eventTitle;
  final DateTime startsAt;
  const GoingButton({
    super.key,
    required this.eventId,
    required this.eventTitle,
    required this.startsAt,
  });

  @override
  ConsumerState<GoingButton> createState() => _GoingButtonState();
}

class _GoingButtonState extends ConsumerState<GoingButton> {
  bool _loading = true;
  bool _going = false;
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(rsvpRepoProvider);
    final going = await repo.isGoing(widget.eventId);
    final count = await repo.goingCount(widget.eventId);
    if (mounted) setState(() { _going = going; _count = count; _loading = false; });
  }

  Future<void> _toggle() async {
    if (!ensureSignedIn(context, action: 'RSVP to events')) return;
    final repo = ref.read(rsvpRepoProvider);
    final notifications = ref.read(notificationServiceProvider);
    final wasGoing = _going;
    // Optimistic update.
    setState(() { _going = !_going; _count += wasGoing ? -1 : 1; });
    try {
      if (wasGoing) {
        await repo.removeRsvp(widget.eventId);
        await notifications.cancelEventReminder(widget.eventId);
      } else {
        await repo.rsvp(widget.eventId);
        await notifications.scheduleEventReminder(
          eventId: widget.eventId,
          title: widget.eventTitle,
          startsAt: widget.startsAt,
        );
      }
      ref.invalidate(goingCountProvider(widget.eventId));
    } catch (e) {
      // Roll back on failure.
      if (mounted) setState(() { _going = wasGoing; _count += wasGoing ? 1 : -1; });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update RSVP: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox(
        height: 48,
        child: Center(child: SizedBox(width: 20, height: 20,
          child: CircularProgressIndicator(strokeWidth: 2))));
    }
    final label = _count > 0
      ? '${_going ? "You're going" : "I'm Going"} • $_count going'
      : (_going ? "You're going" : "I'm Going");
    return SizedBox(
      width: double.infinity,
      child: _going
        ? FilledButton.icon(
            onPressed: _toggle,
            icon: const Icon(Icons.check_circle, color: Colors.white),
            label: Text(label),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
          )
        : OutlinedButton.icon(
            onPressed: _toggle,
            icon: const Icon(Icons.check_circle_outline, color: AppTheme.primary),
            label: Text(label, style: const TextStyle(color: AppTheme.primary)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: AppTheme.primary)),
          ),
    );
  }
}
