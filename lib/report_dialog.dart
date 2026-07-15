import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'firestore_service.dart';

/// Shows a bottom sheet letting the user report another user with a specific
/// reason, then stores it via FirestoreService.reportUser(targetUid, reason).
Future<void> showReportDialog(
  BuildContext context, {
  required String targetUid,
  String? targetName,
}) async {
  const reasons = <(IconData, String)>[
    (Icons.block, 'Spam or unwanted messages'),
    (Icons.warning_amber_rounded, 'Harassment or bullying'),
    (Icons.money_off, 'Scam or fraud'),
    (Icons.flag_outlined, 'Inappropriate content'),
    (Icons.more_horiz, 'Other'),
  ];

  final reason = await showModalBottomSheet<String>(
    context: context,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Row(
              children: [
                const Icon(Icons.flag, color: Colors.red, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    targetName == null || targetName.isEmpty
                        ? 'Report user'
                        : 'Report $targetName',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Why are you reporting this user?',
                  style: TextStyle(fontSize: 12.5, color: AppColors.grey)),
            ),
          ),
          for (final r in reasons)
            ListTile(
              leading: Icon(r.$1, size: 20, color: AppColors.darkBlue),
              title: Text(r.$2),
              onTap: () => Navigator.pop(c, r.$2),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  if (reason == null) return;
  try {
    await FirestoreService().reportUser(targetUid, reason);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Report submitted. Thank you for keeping campus safe.')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not report: $e')));
    }
  }
}
