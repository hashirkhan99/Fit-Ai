import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/challenge_controller.dart';
import '../utils/formatters.dart';
import '../widgets/glass_widgets.dart';
import 'challenge_form_view.dart';
import 'widgets/hub_widgets.dart';

class ChallengesView extends GetView<ChallengeController> {
  const ChallengesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() => LiveList(
          isLoading: controller.isLoading.value,
          error: controller.error.value,
          count: controller.items.length,
          emptyIcon: Icons.emoji_events_outlined,
          emptyText: 'No challenges yet.\nTap + to add the first one.',
          onRetry: controller.listen,
          itemBuilder: (_, i) {
            final a = controller.items[i];
            return RecordCard(
              icon: Icons.emoji_events_rounded,
              color: a.isEnded ? Colors.redAccent : kGreen,
              title: a.title,
              tag: a.category,
              lines: [
                a.description,
                '${a.isEnded ? 'Ended' : 'Ends'} ${formatDate(a.endDate)}',
              ],
              onEdit: () => Get.to(() => ChallengeFormView(existing: a)),
              onDelete: () async {
                if (!await confirmDelete(a.title)) return;
                final ok = await controller.remove(a);
                showResult(
                    ok: ok,
                    success: 'Challenge deleted.',
                    failure: controller.error.value);
              },
            );
          },
        ));
  }
}
