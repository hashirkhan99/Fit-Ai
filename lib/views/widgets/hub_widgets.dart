import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/glass_widgets.dart';

/// Loading / error / empty states for a live list, so each tab only has to
/// describe its rows.
class LiveList extends StatelessWidget {
  const LiveList({
    super.key,
    required this.isLoading,
    required this.error,
    required this.count,
    required this.emptyIcon,
    required this.emptyText,
    required this.onRetry,
    required this.itemBuilder,
  });

  final bool isLoading;
  final String? error;
  final int count;
  final IconData emptyIcon;
  final String emptyText;
  final VoidCallback onRetry;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator(color: kGreen));
    }
    if (error != null && count == 0) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        text: error!,
        action: TextButton(
          onPressed: onRetry,
          child: const Text('Try again', style: TextStyle(color: kGreen)),
        ),
      );
    }
    if (count == 0) return _Message(icon: emptyIcon, text: emptyText);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      physics: const BouncingScrollPhysics(),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: itemBuilder,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: Colors.white30),
            const SizedBox(height: 14),
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, height: 1.4)),
            if (action != null) ...[const SizedBox(height: 8), action!],
          ],
        ),
      ),
    );
  }
}

/// One record row with an edit / delete menu.
class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.tag,
    required this.lines,
    required this.onEdit,
    required this.onDelete,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String tag;
  final List<String> lines;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                if (tag.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(tag,
                      style: TextStyle(
                          color: color, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ],
                for (final line in lines.where((l) => l.isNotEmpty)) ...[
                  const SizedBox(height: 5),
                  Text(line,
                      style: const TextStyle(color: Colors.white70, height: 1.35)),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white54),
            color: const Color(0xFF1B1E1C),
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(
                value: 'delete',
                child: Text('Delete', style: TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Asks before deleting. Returns true when the user confirms.
Future<bool> confirmDelete(String what) async {
  final ok = await Get.dialog<bool>(AlertDialog(
    backgroundColor: const Color(0xFF1B1E1C),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    title: const Text('Delete?', style: TextStyle(fontWeight: FontWeight.w900)),
    content: Text('"$what" will be removed for everyone.',
        style: const TextStyle(color: Colors.white70)),
    actions: [
      TextButton(
        onPressed: () => Get.back(result: false),
        child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
      ),
      TextButton(
        onPressed: () => Get.back(result: true),
        child: const Text('Delete',
            style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800)),
      ),
    ],
  ));
  return ok ?? false;
}

void showResult({required bool ok, required String success, String? failure}) {
  Get.snackbar(
    ok ? 'Done' : 'Something went wrong',
    ok ? success : (failure ?? 'Please try again.'),
    snackPosition: SnackPosition.BOTTOM,
    backgroundColor: const Color(0xFF1B1E1C),
    colorText: Colors.white,
    margin: const EdgeInsets.all(16),
  );
}

InputDecoration hubInput(String label, {IconData? icon}) {
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: Colors.white60),
    prefixIcon: icon == null ? null : Icon(icon, color: Colors.white54),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.06),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: kGreen),
    ),
  );
}

/// Tappable field that shows a picked value (date, time).
class PickerTile extends StatelessWidget {
  const PickerTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: InputDecorator(
        decoration: hubInput(label, icon: icon),
        child: Text(value, style: const TextStyle(fontSize: 16)),
      ),
    );
  }
}

/// Shared page frame for the three forms.
class FormScaffold extends StatelessWidget {
  const FormScaffold({
    super.key,
    required this.title,
    required this.formKey,
    required this.isSaving,
    required this.onSave,
    required this.children,
  });

  final String title;
  final GlobalKey<FormState> formKey;
  final RxBool isSaving;
  final VoidCallback onSave;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final child in children) ...[child, const SizedBox(height: 14)],
              const SizedBox(height: 6),
              Obx(() => ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kGreen,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22)),
                    ),
                    onPressed: isSaving.value ? null : onSave,
                    child: isSaving.value
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.black))
                        : const Text('Save',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
