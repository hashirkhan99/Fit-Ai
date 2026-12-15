import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/notification_controller.dart';
import '../utils/formatters.dart';
import '../widgets/glass_widgets.dart';

/// In-app list of the notifications received in this session.
class NotificationsView extends GetView<NotificationController> {
  const NotificationsView({super.key});

  static const _icons = {
    'challenge': Icons.emoji_events_rounded,
    'announcement': Icons.campaign_rounded,
    'schedule': Icons.schedule_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Obx(() {
        if (controller.inbox.isEmpty) {
          return const Center(
            child: Text('Nothing new yet.', style: TextStyle(color: Colors.white60)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: controller.inbox.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final item = controller.inbox[i];
            return GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_icons[item.message.type] ?? Icons.notifications_rounded,
                      color: kGreen),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.message.title,
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        if (item.message.body.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(item.message.body,
                              style: const TextStyle(color: Colors.white70)),
                        ],
                        const SizedBox(height: 6),
                        Text(formatDateTime(item.receivedAt),
                            style: const TextStyle(color: Colors.white38, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      }),
    );
  }
}
