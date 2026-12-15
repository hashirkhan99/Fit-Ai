import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/announcement_controller.dart';
import '../models/announcement_model.dart';
import '../utils/validators.dart';
import 'widgets/hub_widgets.dart';

/// Post a new announcement, or edit [existing].
class AnnouncementFormView extends StatefulWidget {
  const AnnouncementFormView({super.key, this.existing});
  final AnnouncementModel? existing;

  @override
  State<AnnouncementFormView> createState() => _AnnouncementFormViewState();
}

class _AnnouncementFormViewState extends State<AnnouncementFormView> {
  final _controller = Get.find<AnnouncementController>();
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _topic = TextEditingController(text: widget.existing?.topic);
  late final _message = TextEditingController(text: widget.existing?.message);

  @override
  void dispose() {
    _title.dispose();
    _topic.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await _controller.submit(
      existing: widget.existing,
      title: _title.text,
      topic: _topic.text,
      message: _message.text,
    );
    if (ok) Get.back();
    showResult(ok: ok, success: 'Announcement saved.', failure: _controller.error.value);
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      title: widget.existing == null ? 'New announcement' : 'Edit announcement',
      formKey: _formKey,
      isSaving: _controller.isSaving,
      onSave: _save,
      children: [
        TextFormField(
          controller: _title,
          decoration: hubInput('Title', icon: Icons.title_rounded),
          validator: (v) => Validators.required(v, 'Title'),
        ),
        TextFormField(
          controller: _topic,
          decoration: hubInput('Topic (optional)', icon: Icons.label_rounded),
        ),
        TextFormField(
          controller: _message,
          maxLines: 5,
          decoration: hubInput('Message'),
          validator: (v) => Validators.required(v, 'Message'),
        ),
      ],
    );
  }
}
