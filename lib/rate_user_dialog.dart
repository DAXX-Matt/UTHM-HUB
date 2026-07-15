import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'firestore_service.dart';

/// Star-rating dialog. Submitting twice for the same person just
/// updates your previous review (no double counting).
Future<void> showRatingDialog(
  BuildContext context, {
  required String targetUid,
  required String targetName,
}) async {
  double stars = 5;
  final commentCtrl = TextEditingController();
  bool saving = false;

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (c) => StatefulBuilder(
      builder: (c, setDialog) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Rate $targetName',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                final filled = i < stars;
                return IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  iconSize: 36,
                  icon: Icon(
                    filled ? Icons.star_rounded : Icons.star_border_rounded,
                    color: Colors.amber,
                  ),
                  onPressed: saving
                      ? null
                      : () => setDialog(() => stars = (i + 1).toDouble()),
                );
              }),
            ),
            const SizedBox(height: 6),
            Text('${stars.toInt()} / 5',
                style: const TextStyle(color: AppColors.grey, fontSize: 13)),
            const SizedBox(height: 14),
            TextField(
              controller: commentCtrl,
              maxLines: 3,
              maxLength: 200,
              decoration: const InputDecoration(
                hintText: 'Write a short comment (optional)',
                prefixIcon: Icon(Iconsax.message_edit),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: saving
                ? null
                : () async {
                    setDialog(() => saving = true);
                    try {
                      await FirestoreService().submitReview(
                        targetUid: targetUid,
                        rating: stars,
                        comment: commentCtrl.text.trim(),
                      );
                      if (c.mounted) Navigator.pop(c);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Thanks for your review!')));
                      }
                    } catch (e) {
                      setDialog(() => saving = false);
                      if (c.mounted) {
                        ScaffoldMessenger.of(c).showSnackBar(SnackBar(
                            content: Text('Failed: $e'),
                            backgroundColor: AppColors.danger));
                      }
                    }
                  },
            child: saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Submit'),
          ),
        ],
      ),
    ),
  );
}
