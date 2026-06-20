import 'package:flutter/material.dart';
import '../utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../repositories/report_repository.dart';
import '../supabase_client.dart';
import '../../features/admin/claims_screen.dart';

class ReportButton extends ConsumerWidget {
  final String? placeId;
  final String? eventId;
  final String? reviewId;
  final Color? color;

  const ReportButton({
    super.key,
    this.placeId,
    this.eventId,
    this.reviewId,
    this.color,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: Icon(Icons.flag_outlined, color: color ?? Colors.grey),
      tooltip: 'Report',
      onPressed: () => _showReportDialog(context, ref),
    );
  }

  Future<void> _showReportDialog(BuildContext context, WidgetRef ref) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to report content')));
      return;
    }

    final reasons = [
      'Fake or misleading information',
      'Inappropriate content',
      'Spam',
      'Closed or no longer exists',
      'Wrong location or category',
      'Other',
    ];

    String? selectedReason;
    final otherController = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.flag, color: Colors.red, size: 20),
              const SizedBox(width: 8),
              Text('Report', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 6),
            Text('Select a reason for reporting this content.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
            const SizedBox(height: 16),
            RadioGroup<String>(
              groupValue: selectedReason,
              onChanged: (v) => ss(() => selectedReason = v),
              child: Column(mainAxisSize: MainAxisSize.min, children: reasons.map((r) => RadioListTile<String>(
                value: r,
                title: Text(r, style: const TextStyle(fontSize: 14)),
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: AppTheme.primary,
              )).toList()),
            ),
            if (selectedReason == 'Other') ...[
              const SizedBox(height: 8),
              TextField(
                controller: otherController,
                maxLines: 2,
                decoration: const InputDecoration(hintText: 'Describe the issue...'),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: selectedReason == null ? null : () async {
                final reason = selectedReason == 'Other'
                  ? otherController.text.trim().isEmpty ? 'Other' : otherController.text.trim()
                  : selectedReason!;
                try {
                  final repo = ref.read(reportRepoProvider);
                  if (placeId != null) await repo.reportPlace(placeId!, reason);
                  if (eventId != null) await repo.reportEvent(eventId!, reason);
                  if (reviewId != null) await repo.reportReview(reviewId!, reason);
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ref.invalidate(pendingReportsProvider);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('✅ Report submitted. We will review it shortly.'),
                      backgroundColor: AppTheme.primary));
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
                  }
                }
              },
              child: const Text('Submit Report'),
            ),
          ]),
        ),
      ),
    );
  }
}