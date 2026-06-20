import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/bookmark_repository.dart';
import '../utils/auth_guard.dart';
import '../../app/theme.dart';
import '../../features/profile/screens/saved_screen.dart';



class BookmarkButton extends ConsumerStatefulWidget {
  final String? placeId;
  final String? eventId;
  final Color? color;
  const BookmarkButton({super.key, this.placeId, this.eventId, this.color});

  @override
  ConsumerState<BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends ConsumerState<BookmarkButton> {
  bool _loading = true;
  bool _saved = false;



  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final saved = await ref.read(bookmarkRepoProvider).isBookmarked(
      placeId: widget.placeId, eventId: widget.eventId);
    if (mounted) setState(() { _saved = saved; _loading = false; });
  }

  Future<void> _toggle() async {
  if (!ensureSignedIn(context, action: 'save spots')) return;
  final repo = ref.read(bookmarkRepoProvider);
  final wasBookmarked = _saved;
  setState(() => _saved = !_saved);
  try {
    if (wasBookmarked) {
      await repo.removeBookmark(placeId: widget.placeId, eventId: widget.eventId);
    } else {
      await repo.bookmark(placeId: widget.placeId, eventId: widget.eventId);
    }
    if (widget.placeId != null) ref.invalidate(savedPlacesProvider);
    if (widget.eventId != null) ref.invalidate(savedEventsProvider);
  } catch (e) {
    if (mounted) setState(() => _saved = wasBookmarked);
    debugPrint('Bookmark error: $e');
  }
}

  @override
Widget build(BuildContext context) {
  if (_loading) {
    return const SizedBox(
    width: 40, height: 40,
    child: Center(child: SizedBox(width: 18, height: 18,
      child: CircularProgressIndicator(strokeWidth: 2))));
  }
  return IconButton(
    icon: Icon(
      _saved ? Icons.bookmark : Icons.bookmark_outline,
      color: _saved ? AppTheme.primary : (widget.color ?? Colors.grey)),
    onPressed: _toggle,
  );
}
}