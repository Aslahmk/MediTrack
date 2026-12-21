import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/validators.dart';
import '../../models/medication_schedule.dart';
import '../../models/medicine.dart';
import '../../providers/app_providers.dart';

class MedicineFormScreen extends ConsumerStatefulWidget {
  final int? medicineId;

  const MedicineFormScreen({super.key, this.medicineId});

  @override
  ConsumerState<MedicineFormScreen> createState() => _MedicineFormScreenState();
}

class _MedicineFormScreenState extends ConsumerState<MedicineFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _dosageCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();
  final _stockCtrl = TextEditingController(text: '30');
  final _unitsPerDoseCtrl = TextEditingController(text: '1');
  final _refillThresholdCtrl = TextEditingController(text: '5');
  final _notesCtrl = TextEditingController();

  String _type = AppConstants.medicineTypes.first;
  int _colorValue = AppConstants.medicineColors.first;
  DateTime _startDate = AppDateUtils.dateOnly(DateTime.now());
  DateTime? _endDate;
  bool _isArchived = false;
  bool _isDemo = false;

  // Schedule config
  bool _scheduleEnabled = true;
  ScheduleFrequency _frequency = ScheduleFrequency.daily;
  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5, 6, 7};
  final List<TimeOfDay> _reminderTimes = [const TimeOfDay(hour: 8, minute: 0)];
  bool _remindersEnabled = true;

  bool _loaded = false;
  bool _saving = false;

  bool get _isEditing => widget.medicineId != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loadExisting();
    } else {
      _loaded = true;
    }
  }

  Future<void> _loadExisting() async {
    final med = await ref
        .read(medicineRepositoryProvider)
        .getMedicineById(widget.medicineId!);
    final schedules = await ref
        .read(scheduleRepositoryProvider)
        .getSchedulesForMedicine(widget.medicineId!);

    if (med != null && mounted) {
      _nameCtrl.text = med.name;
      _dosageCtrl.text = med.dosage;
      _instructionsCtrl.text = med.instructions;
      _stockCtrl.text = AppDateUtils.formatStock(med.availableStock);
      _unitsPerDoseCtrl.text = AppDateUtils.formatStock(med.unitsPerDose);
      _refillThresholdCtrl.text = AppDateUtils.formatStock(med.refillThreshold);
      _notesCtrl.text = med.notes;
      _type = med.type;
      _colorValue = med.colorValue;
      _startDate = med.startDate;
      _endDate = med.endDate;
      _isArchived = med.isArchived;
      _isDemo = med.isDemo;

      if (schedules.isNotEmpty) {
        final s = schedules.first;
        _scheduleEnabled = s.isActive;
        _frequency = s.frequency;
        _selectedWeekdays
          ..clear()
          ..addAll(s.weekdays);
        _reminderTimes.clear();
        for (final t in s.times) {
          final (h, m) = AppDateUtils.parseTimeHHmm(t);
          _reminderTimes.add(TimeOfDay(hour: h, minute: m));
        }
        _remindersEnabled = s.remindersEnabled;
      } else {
        _scheduleEnabled = false;
      }
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _instructionsCtrl.dispose();
    _stockCtrl.dispose();
    _unitsPerDoseCtrl.dispose();
    _refillThresholdCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _startDate = AppDateUtils.dateOnly(picked);
        if (_endDate != null && _endDate!.isBefore(_startDate)) {
          _endDate = null;
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate.add(const Duration(days: 30)),
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _endDate = AppDateUtils.dateOnly(picked));
    }
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 20, minute: 0),
    );
    if (picked == null) return;
    final exists = _reminderTimes.any(
      (t) => t.hour == picked.hour && t.minute == picked.minute,
    );
    if (exists) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('That reminder time is already added.')),
        );
      }
      return;
    }
    setState(() {
      _reminderTimes.add(picked);
      _reminderTimes.sort(
        (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
      );
    });
  }

  Future<void> _editTime(int index) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTimes[index],
    );
    if (picked == null) return;
    setState(() {
      _reminderTimes[index] = picked;
      _reminderTimes.sort(
        (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
      );
    });
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) return;
    if (_scheduleEnabled) {
      if (_reminderTimes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Add at least one reminder time.')),
        );
        return;
      }
      if (_frequency == ScheduleFrequency.weekdays &&
          _selectedWeekdays.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Select at least one weekday.')),
        );
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final medicine = Medicine(
        id: widget.medicineId,
        name: _nameCtrl.text.trim(),
        dosage: _dosageCtrl.text.trim(),
        type: _type,
        instructions: _instructionsCtrl.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        availableStock: double.parse(_stockCtrl.text.trim()),
        unitsPerDose: double.parse(_unitsPerDoseCtrl.text.trim()),
        refillThreshold: double.parse(_refillThresholdCtrl.text.trim()),
        notes: _notesCtrl.text.trim(),
        colorValue: _colorValue,
        isArchived: _isArchived,
        isDemo: _isDemo,
        createdAt: now,
        updatedAt: now,
      );

      final schedules = <MedicationSchedule>[];
      if (_scheduleEnabled && !_isArchived) {
        final times = _reminderTimes
            .map((t) => AppDateUtils.formatTimeHHmm(t.hour, t.minute))
            .toSet()
            .toList()
          ..sort();
        schedules.add(
          MedicationSchedule(
            medicineId: widget.medicineId ?? 0,
            frequency: _frequency,
            weekdays: _frequency == ScheduleFrequency.daily
                ? const [1, 2, 3, 4, 5, 6, 7]
                : (_selectedWeekdays.toList()..sort()),
            times: times,
            startDate: _startDate,
            endDate: _endDate,
            remindersEnabled: _remindersEnabled,
            isActive: true,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      if (_remindersEnabled && _scheduleEnabled && !_isArchived) {
        await ref.read(notificationServiceProvider).requestPermissions();
      }

      await ref.read(appActionsProvider).saveMedicineWithSchedules(
            medicine: medicine,
            schedules: schedules,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing ? 'Medicine updated.' : 'Medicine added.',
            ),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save medicine: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit Medicine' : 'Add Medicine'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Medicine' : 'Add Medicine'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            _SectionCard(
              title: 'Medicine Details',
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Medicine name *',
                    hintText: 'Enter name from your prescription',
                  ),
                  validator: (v) =>
                      AppValidators.requiredText(v, field: 'Medicine name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _dosageCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Prescribed dosage *',
                    hintText: 'e.g., as written on your label',
                  ),
                  validator: (v) =>
                      AppValidators.requiredText(v, field: 'Prescribed dosage'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _type,
                  decoration: const InputDecoration(labelText: 'Medicine type'),
                  items: AppConstants.medicineTypes
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: Row(
                            children: [
                              Icon(AppConstants.medicineTypeIcon(t), size: 18),
                              const SizedBox(width: 8),
                              Text(t),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _type = value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _instructionsCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Prescription instructions (optional)',
                    hintText: 'Your entered instructions (e.g., after meal)',
                  ),
                ),
                const SizedBox(height: 14),
                Text('Display color', style: textTheme.bodyMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: AppConstants.medicineColors.map((c) {
                    final selected = c == _colorValue;
                    return InkWell(
                      onTap: () => setState(() => _colorValue = c),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: selected
                              ? Border.all(color: scheme.onSurface, width: 2.5)
                              : null,
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Schedule & Reminders',
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable schedule'),
                  subtitle: const Text(
                    'Generate daily doses and track adherence',
                  ),
                  value: _scheduleEnabled,
                  onChanged: (val) => setState(() => _scheduleEnabled = val),
                ),
                if (_scheduleEnabled) ...[
                  const Divider(),
                  const SizedBox(height: 8),
                  SegmentedButton<ScheduleFrequency>(
                    segments: const [
                      ButtonSegment(
                        value: ScheduleFrequency.daily,
                        label: Text('Daily'),
                        icon: Icon(Icons.repeat_rounded, size: 18),
                      ),
                      ButtonSegment(
                        value: ScheduleFrequency.weekdays,
                        label: Text('Weekdays'),
                        icon: Icon(Icons.date_range_rounded, size: 18),
                      ),
                    ],
                    selected: {_frequency},
                    onSelectionChanged: (sel) =>
                        setState(() => _frequency = sel.first),
                  ),
                  if (_frequency == ScheduleFrequency.weekdays) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: List.generate(7, (idx) {
                        final weekday = idx + 1;
                        final selected = _selectedWeekdays.contains(weekday);
                        return FilterChip(
                          label: Text(AppDateUtils.weekdayLabel(weekday)),
                          selected: selected,
                          onSelected: (val) {
                            setState(() {
                              if (val) {
                                _selectedWeekdays.add(weekday);
                              } else {
                                _selectedWeekdays.remove(weekday);
                              }
                            });
                          },
                        );
                      }),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text('Reminder times', style: textTheme.titleMedium),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _addTime,
                        icon: const Icon(Icons.add_alarm_rounded, size: 18),
                        label: const Text('Add time'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(_reminderTimes.length, (index) {
                      final t = _reminderTimes[index];
                      return InputChip(
                        avatar: const Icon(Icons.access_time_rounded, size: 16),
                        label: Text(
                            AppDateUtils.formatTimeOfDay(t.hour, t.minute)),
                        onPressed: () => _editTime(index),
                        onDeleted: _reminderTimes.length > 1
                            ? () =>
                                setState(() => _reminderTimes.removeAt(index))
                            : null,
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Local notifications'),
                    subtitle: const Text(
                      'Notify on this device at scheduled times',
                    ),
                    value: _remindersEnabled,
                    onChanged: (val) => setState(() => _remindersEnabled = val),
                  ),
                ],
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_rounded),
                  title: const Text('Start date'),
                  subtitle: Text(AppDateUtils.formatShortDate(_startDate)),
                  trailing: const Icon(Icons.edit_calendar_rounded),
                  onTap: _pickStartDate,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_available_rounded),
                  title: const Text('End date'),
                  subtitle: Text(
                    _endDate == null
                        ? 'Ongoing (no end date)'
                        : AppDateUtils.formatShortDate(_endDate!),
                  ),
                  trailing: _endDate == null
                      ? const Icon(Icons.add_rounded)
                      : IconButton(
                          tooltip: 'Set as ongoing',
                          onPressed: () => setState(() => _endDate = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                  onTap: _pickEndDate,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Stock & Refill Tracking',
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _stockCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Available stock *',
                        ),
                        validator: (v) => AppValidators.nonNegativeNumber(
                          v,
                          field: 'Available stock',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _unitsPerDoseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Units per dose *',
                        ),
                        validator: (v) => AppValidators.positiveNumber(
                          v,
                          field: 'Units per dose',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _refillThresholdCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Low-stock refill threshold *',
                    helperText:
                        'Shows a refill warning when stock reaches this level',
                  ),
                  validator: (v) => AppValidators.nonNegativeNumber(
                    v,
                    field: 'Refill threshold',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Additional Notes',
              children: [
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'Any personal tracking notes',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_isEditing ? 'Save Changes' : 'Save Medicine'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SectionCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
