import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/notification_controller.dart';
import '../widgets/glass_widgets.dart';
import 'announcement_form_view.dart';
import 'announcements_view.dart';
import 'challenge_form_view.dart';
import 'challenges_view.dart';
import 'notifications_view.dart';
import 'schedule_form_view.dart';
import 'schedule_view.dart';

/// Home of the fitness hub: three live tabs, a bell and an add button.
/// Pure UI: every piece of data comes from a GetX controller.
class HubView extends StatefulWidget {
  const HubView({super.key});

  @override
  State<HubView> createState() => _HubViewState();
}

class _HubViewState extends State<HubView> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);
  final _notifications = Get.find<NotificationController>();

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _add() {
    switch (_tabs.index) {
      case 0:
        Get.to(() => const ChallengeFormView());
      case 1:
        Get.to(() => const AnnouncementFormView());
      default:
        Get.to(() => const ScheduleFormView());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('Fitness Hub', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          Obx(() => IconButton(
                tooltip: 'Notifications',
                onPressed: () {
                  _notifications.markAllRead();
                  Get.to(() => const NotificationsView());
                },
                icon: Badge(
                  isLabelVisible: _notifications.unread.value > 0,
                  label: Text('${_notifications.unread.value}'),
                  child: const Icon(Icons.notifications_rounded),
                ),
              )),
          const SizedBox(width: 6),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: kGreen,
          labelColor: kGreen,
          unselectedLabelColor: Colors.white60,
          dividerColor: Colors.transparent,
          // Three long labels have to fit a phone's width.
          labelPadding: EdgeInsets.zero,
          labelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          tabs: const [
            Tab(text: 'Challenges'),
            Tab(text: 'Announcements'),
            Tab(text: 'Schedule'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [ChallengesView(), AnnouncementsView(), ScheduleView()],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kGreen,
        foregroundColor: Colors.black,
        onPressed: _add,
        child: const Icon(Icons.add_rounded),
      ),
    );
  }
}
