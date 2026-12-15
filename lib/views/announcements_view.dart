import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/announcement_controller.dart';
import '../utils/formatters.dart';
import '../widgets/glass_widgets.dart';
import 'announcement_form_view.dart';
import 'widgets/hub_widgets.dart';

class AnnouncementsView extends GetView<AnnouncementController> {
  const AnnouncementsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() => LiveList(
          isLoading: controller.isLoading.value,
          error: controller.error.value,
          count: controller.items.length,
          emptyIcon: Icons.campaign_outlined,
          emptyText: 'No announcements yet.\nTap + to post one.',
          onRetry: controller.listen,
          itemBuilder: (_, i) {
            final a = controller.items[i];
            return RecordCard(
              icon: Icons.campaign_rounded,
              color: kOrange,
              title: a.title,
              tag: a.topic,
              lines: [a.message, formatDateTime(a.postedAt)],
              onEdit: () => Get.to(() => AnnouncementFormView(existing: a)),
              onDelete: () async {
                if (!await confirmDelete(a.title)) return;
                final ok = await controller.remove(a);
                showResult(
                    ok: ok,
                    success: 'Announcement deleted.',
                    failure: controller.error.value);
              },
            );
          },
        ));
  }
}
