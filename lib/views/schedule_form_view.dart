import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/schedule_controller.dart';
import '../models/workout_session_model.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'widgets/hub_widgets.dart';

/// Add a workout session to the weekly schedule, or edit [existing].
class ScheduleFormView extends StatefulWidget {
  const ScheduleFormView({super.key, this.existing});
  final WorkoutSessionModel? existing;

  @override
  State<ScheduleFormView> createState() => _ScheduleFormViewState();
}

class _ScheduleFormViewState extends State<ScheduleFormView> {
  final _controller = Get.find<ScheduleController>();
  final _formKey = GlobalKey<FormState>();
  late final _workout = TextEditingController(text: widget.existing?.workout);
  late final _trainer = TextEditingController(text: widget.existing?.trainer);
  late final _location = TextEditingController(text: widget.existing?.location);
  late String _day = widget.existing?.day ?? kWeekDays.first;
  late String _start = widget.existing?.startTime ?? '08:30';
  late String _end = widget.existing?.endTime ?? '10:00';

  @override
  void dispose() {
    _workout.dispose();
    _trainer.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: textToTime(start ? _start : _end),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = timeToText(picked);
      } else {
        _end = timeToText(picked);
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final problem = _controller.validateTimes(_start, _end);
    if (problem != null) {
      showResult(ok: false, success: '', failure: problem);
      return;
    }
    final ok = await _controller.submit(
      existing: widget.existing,
      workout: _workout.text,
      trainer: _trainer.text,
      location: _location.text,
      day: _day,
      startTime: _start,
      endTime: _end,
    );
    if (ok) Get.back();
    showResult(ok: ok, success: 'Session saved.', failure: _controller.error.value);
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      title: widget.existing == null ? 'New session' : 'Edit session',
      formKey: _formKey,
      isSaving: _controller.isSaving,
      onSave: _save,
      children: [
        TextFormField(
          controller: _workout,
          decoration: hubInput('Workout', icon: Icons.fitness_center_rounded),
          validator: (v) => Validators.required(v, 'Workout'),
        ),
        TextFormField(
          controller: _trainer,
          decoration: hubInput('Trainer', icon: Icons.person_rounded),
        ),
        TextFormField(
          controller: _location,
          decoration: hubInput('Location', icon: Icons.place_rounded),
        ),
        DropdownButtonFormField<String>(
          initialValue: _day,
          dropdownColor: const Color(0xFF1B1E1C),
          decoration: hubInput('Day', icon: Icons.today_rounded),
          items: [
            for (final d in kWeekDays) DropdownMenuItem(value: d, child: Text(d)),
          ],
          onChanged: (v) => setState(() => _day = v ?? _day),
        ),
        Row(
          children: [
            Expanded(
              child: PickerTile(
                label: 'Starts',
                value: prettyTime(_start),
                icon: Icons.schedule_rounded,
                onTap: () => _pickTime(start: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PickerTile(
                label: 'Ends',
                value: prettyTime(_end),
                icon: Icons.schedule_rounded,
                onTap: () => _pickTime(start: false),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
