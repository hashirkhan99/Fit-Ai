import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/schedule_controller.dart';
import '../utils/formatters.dart';
import 'schedule_form_view.dart';
import 'widgets/hub_widgets.dart';

class ScheduleView extends GetView<ScheduleController> {
  const ScheduleView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() => LiveList(
          isLoading: controller.isLoading.value,
          error: controller.error.value,
          count: controller.items.length,
          emptyIcon: Icons.calendar_month_outlined,
          emptyText: 'No workout sessions yet.\nTap + to add one.',
          onRetry: controller.listen,
          itemBuilder: (_, i) {
            final c = controller.items[i];
            return RecordCard(
              icon: Icons.schedule_rounded,
              color: const Color(0xFF64B5F6),
              title: c.workout,
              tag: '${c.day} · ${prettyTime(c.startTime)} - ${prettyTime(c.endTime)}',
              lines: [
                [c.trainer, c.location].where((s) => s.isNotEmpty).join(' · '),
              ],
              onEdit: () => Get.to(() => ScheduleFormView(existing: c)),
              onDelete: () async {
                if (!await confirmDelete(c.workout)) return;
                final ok = await controller.remove(c);
                showResult(
                    ok: ok, success: 'Session deleted.', failure: controller.error.value);
              },
            );
          },
        ));
  }
}
