import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/challenge_controller.dart';
import '../models/challenge_model.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'widgets/hub_widgets.dart';

/// Add a new challenge, or edit [existing].
class ChallengeFormView extends StatefulWidget {
  const ChallengeFormView({super.key, this.existing});
  final ChallengeModel? existing;

  @override
  State<ChallengeFormView> createState() => _ChallengeFormViewState();
}

class _ChallengeFormViewState extends State<ChallengeFormView> {
  final _controller = Get.find<ChallengeController>();
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _category = TextEditingController(text: widget.existing?.category);
  late final _description = TextEditingController(text: widget.existing?.description);
  late DateTime _endDate =
      widget.existing?.endDate ?? DateTime.now().add(const Duration(days: 7));

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await _controller.submit(
      existing: widget.existing,
      title: _title.text,
      category: _category.text,
      description: _description.text,
      endDate: _endDate,
    );
    if (ok) Get.back();
    showResult(ok: ok, success: 'Challenge saved.', failure: _controller.error.value);
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      title: widget.existing == null ? 'New challenge' : 'Edit challenge',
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
          controller: _category,
          decoration: hubInput('Category', icon: Icons.category_rounded),
          validator: (v) => Validators.required(v, 'Category'),
        ),
        TextFormField(
          controller: _description,
          maxLines: 4,
          decoration: hubInput('Description'),
        ),
        PickerTile(
          label: 'Ends on',
          value: formatDate(_endDate),
          icon: Icons.event_rounded,
          onTap: _pickDate,
        ),
      ],
    );
  }
}
