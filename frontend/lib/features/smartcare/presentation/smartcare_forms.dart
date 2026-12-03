import 'package:flutter/material.dart';

import '../data/smartcare_models.dart';

Future<SmartCareHealthProfileRequest?> showHealthProfileEditor(
  BuildContext context, {
  SmartCareHealthProfile? profile,
}) => showDialog<SmartCareHealthProfileRequest>(
  context: context,
  builder: (_) => _HealthProfileForm(profile: profile),
);

Future<SmartCareHealthRecordRequest?> showHealthRecordEditor(
  BuildContext context,
) => showDialog<SmartCareHealthRecordRequest>(
  context: context,
  builder: (_) => const _HealthRecordForm(),
);

Future<SmartCareVaccinationRequest?> showVaccinationEditor(
  BuildContext context,
) => showDialog<SmartCareVaccinationRequest>(
  context: context,
  builder: (_) => const _VaccinationForm(),
);

Future<SmartCareTreatmentRequest?> showTreatmentEditor(
  BuildContext context, {
  SmartCareTreatment? treatment,
}) => showDialog<SmartCareTreatmentRequest>(
  context: context,
  builder: (_) => _TreatmentForm(treatment: treatment),
);

Future<SmartCareVeterinaryVisitRequest?> showVeterinaryVisitEditor(
  BuildContext context, {
  required List<SmartCareHealthRecord> records,
}) => showDialog<SmartCareVeterinaryVisitRequest>(
  context: context,
  builder: (_) => _VeterinaryVisitForm(records: records),
);

Future<Object?> showReminderEditor(
  BuildContext context, {
  SmartCareReminder? reminder,
  int? relatedRecordId,
}) => showDialog<Object>(
  context: context,
  builder: (_) =>
      _ReminderForm(reminder: reminder, relatedRecordId: relatedRecordId),
);

class _HealthProfileForm extends StatefulWidget {
  const _HealthProfileForm({this.profile});

  final SmartCareHealthProfile? profile;

  @override
  State<_HealthProfileForm> createState() => _HealthProfileFormState();
}

class _HealthProfileFormState extends State<_HealthProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _notes;
  late final TextEditingController _allergies;
  late final TextEditingController _considerations;
  late String _status;
  DateTime? _lastReviewed;
  DateTime? _nextReview;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _notes = TextEditingController(text: profile?.healthNotes ?? '');
    _allergies = TextEditingController(text: profile?.knownAllergies ?? '');
    _considerations = TextEditingController(
      text: profile?.healthConsiderations ?? '',
    );
    _status = profile?.healthStatus ?? 'NOT_RECORDED';
    _lastReviewed = profile?.lastReviewedAt?.toLocal();
    _nextReview = profile?.nextReviewAt?.toLocal();
  }

  @override
  void dispose() {
    _notes.dispose();
    _allergies.dispose();
    _considerations.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('smartCare.profile.form'),
    title: Text(
      widget.profile == null ? 'Create health profile' : 'Edit health profile',
    ),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                key: const Key('smartCare.profile.status'),
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Recorded status'),
                items: const [
                  DropdownMenuItem(
                    value: 'NOT_RECORDED',
                    child: Text('Not recorded'),
                  ),
                  DropdownMenuItem(
                    value: 'REQUIRES_REVIEW',
                    child: Text('Requires review'),
                  ),
                  DropdownMenuItem(
                    value: 'UNDER_CARE',
                    child: Text('Under care'),
                  ),
                  DropdownMenuItem(value: 'STABLE', child: Text('Stable')),
                ],
                onChanged: (value) => setState(() {
                  if (value != null) {
                    _status = value;
                  }
                }),
              ),
              _textField(
                controller: _notes,
                label: 'Health notes',
                maxLines: 3,
              ),
              _textField(
                controller: _allergies,
                label: 'Known allergies',
                maxLines: 2,
              ),
              _textField(
                controller: _considerations,
                label: 'Health considerations',
                maxLines: 2,
              ),
              _DatePickerField(
                label: 'Last health review',
                value: _lastReviewed,
                onChanged: (value) => setState(() => _lastReviewed = value),
              ),
              _DatePickerField(
                label: 'Next health review',
                value: _nextReview,
                onChanged: (value) => setState(() => _nextReview = value),
              ),
              if (_lastReviewed != null &&
                  _nextReview != null &&
                  _nextReview!.isBefore(_lastReviewed!))
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Next review cannot be before the last review.',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('smartCare.profile.save'),
        onPressed: _save,
        child: const Text('Save profile'),
      ),
    ],
  );

  void _save() {
    if (!_formKey.currentState!.validate() ||
        (_lastReviewed != null &&
            _nextReview != null &&
            _nextReview!.isBefore(_lastReviewed!))) {
      return;
    }
    Navigator.pop(
      context,
      SmartCareHealthProfileRequest(
        healthStatus: _status,
        healthNotes: _nullable(_notes.text),
        knownAllergies: _nullable(_allergies.text),
        healthConsiderations: _nullable(_considerations.text),
        lastReviewedAt: _lastReviewed,
        nextReviewAt: _nextReview,
      ),
    );
  }
}

class _HealthRecordForm extends StatefulWidget {
  const _HealthRecordForm();

  @override
  State<_HealthRecordForm> createState() => _HealthRecordFormState();
}

class _HealthRecordFormState extends State<_HealthRecordForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _summary = TextEditingController();
  DateTime _occurredAt = DateTime.now();

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add health record'),
    content: SizedBox(
      width: 480,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _textField(
              controller: _title,
              label: 'Record title',
              required: true,
              maxLength: 180,
            ),
            _textField(controller: _summary, label: 'Notes', maxLines: 3),
            _DatePickerField(
              label: 'Record date',
              value: _occurredAt,
              onChanged: (value) {
                if (value != null) {
                  setState(() => _occurredAt = value);
                }
              },
              required: true,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('smartCare.record.save'),
        onPressed: () {
          if (!_formKey.currentState!.validate()) {
            return;
          }
          Navigator.pop(
            context,
            SmartCareHealthRecordRequest(
              title: _title.text.trim(),
              summary: _nullable(_summary.text),
              occurredAt: _occurredAt,
            ),
          );
        },
        child: const Text('Save record'),
      ),
    ],
  );
}

class _VaccinationForm extends StatefulWidget {
  const _VaccinationForm();

  @override
  State<_VaccinationForm> createState() => _VaccinationFormState();
}

class _VaccinationFormState extends State<_VaccinationForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _type = TextEditingController();
  final _product = TextEditingController();
  final _administeredBy = TextEditingController();
  final _notes = TextEditingController();
  final _reference = TextEditingController();
  DateTime _administeredOn = _today();
  DateTime? _nextDueOn;

  @override
  void dispose() {
    _name.dispose();
    _type.dispose();
    _product.dispose();
    _administeredBy.dispose();
    _notes.dispose();
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record vaccination'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _textField(
                controller: _name,
                label: 'Vaccination name',
                required: true,
                maxLength: 160,
              ),
              _textField(controller: _type, label: 'Type', maxLength: 80),
              _DatePickerField(
                label: 'Administration date',
                value: _administeredOn,
                required: true,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _administeredOn = value);
                  }
                },
              ),
              _DatePickerField(
                label: 'Next due date (optional)',
                value: _nextDueOn,
                onChanged: (value) => setState(() => _nextDueOn = value),
              ),
              if (_nextDueOn != null && _nextDueOn!.isBefore(_administeredOn))
                const _DateValidationText(
                  'Next due date cannot be before the administration date.',
                ),
              _textField(
                controller: _product,
                label: 'Product details',
                maxLines: 2,
              ),
              _textField(
                controller: _administeredBy,
                label: 'Administered by',
                maxLength: 160,
              ),
              _textField(controller: _notes, label: 'Notes', maxLines: 2),
              _textField(
                controller: _reference,
                label: 'Supporting reference',
                maxLength: 255,
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('smartCare.vaccination.save'),
        onPressed: () {
          if (!_formKey.currentState!.validate() ||
              (_nextDueOn != null && _nextDueOn!.isBefore(_administeredOn))) {
            return;
          }
          Navigator.pop(
            context,
            SmartCareVaccinationRequest(
              vaccinationName: _name.text.trim(),
              vaccinationType: _nullable(_type.text),
              administeredOn: _administeredOn,
              nextDueOn: _nextDueOn,
              productDetails: _nullable(_product.text),
              administeredBy: _nullable(_administeredBy.text),
              notes: _nullable(_notes.text),
              supportingReference: _nullable(_reference.text),
            ),
          );
        },
        child: const Text('Save vaccination'),
      ),
    ],
  );
}

class _TreatmentForm extends StatefulWidget {
  const _TreatmentForm({this.treatment});

  final SmartCareTreatment? treatment;

  @override
  State<_TreatmentForm> createState() => _TreatmentFormState();
}

class _TreatmentFormState extends State<_TreatmentForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _reason;
  late final TextEditingController _description;
  late final TextEditingController _medication;
  late final TextEditingController _dosage;
  late final TextEditingController _route;
  late final TextEditingController _frequency;
  late final TextEditingController _outcome;
  late final TextEditingController _notes;
  late final TextEditingController _administeredBy;
  late DateTime _startedOn;
  DateTime? _endedOn;

  @override
  void initState() {
    super.initState();
    final treatment = widget.treatment;
    _reason = TextEditingController(text: treatment?.treatmentReason ?? '');
    _description = TextEditingController(
      text: treatment?.treatmentDescription ?? '',
    );
    _medication = TextEditingController(text: treatment?.medicationName ?? '');
    _dosage = TextEditingController(text: treatment?.dosage ?? '');
    _route = TextEditingController(text: treatment?.administrationRoute ?? '');
    _frequency = TextEditingController(text: treatment?.frequency ?? '');
    _outcome = TextEditingController(text: treatment?.outcome ?? '');
    _notes = TextEditingController(text: treatment?.notes ?? '');
    _administeredBy = TextEditingController(
      text: treatment?.administeredBy ?? '',
    );
    _startedOn = treatment?.startedOn.toLocal() ?? _today();
    _endedOn = treatment?.endedOn?.toLocal();
  }

  @override
  void dispose() {
    _reason.dispose();
    _description.dispose();
    _medication.dispose();
    _dosage.dispose();
    _route.dispose();
    _frequency.dispose();
    _outcome.dispose();
    _notes.dispose();
    _administeredBy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.treatment == null ? 'Add treatment' : 'Edit treatment'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _textField(
                controller: _reason,
                label: 'Reason for treatment',
                required: true,
                maxLines: 2,
              ),
              _textField(
                controller: _description,
                label: 'Treatment description',
                required: true,
                maxLines: 2,
              ),
              _textField(controller: _medication, label: 'Medication name'),
              _textField(
                controller: _dosage,
                label: 'Dosage (as supplied)',
                helperText: 'Enter only a dosage provided by a veterinarian.',
              ),
              _textField(controller: _route, label: 'Administration route'),
              _textField(controller: _frequency, label: 'Frequency'),
              _DatePickerField(
                label: 'Start date',
                value: _startedOn,
                required: true,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _startedOn = value);
                  }
                },
              ),
              _DatePickerField(
                label: 'End date (optional)',
                value: _endedOn,
                onChanged: (value) => setState(() => _endedOn = value),
              ),
              if (_endedOn != null && _endedOn!.isBefore(_startedOn))
                const _DateValidationText(
                  'End date cannot be before the start date.',
                ),
              _textField(controller: _outcome, label: 'Outcome'),
              _textField(controller: _notes, label: 'Notes', maxLines: 2),
              _textField(controller: _administeredBy, label: 'Administered by'),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('smartCare.treatment.save'),
        onPressed: () {
          if (!_formKey.currentState!.validate() ||
              (_endedOn != null && _endedOn!.isBefore(_startedOn))) {
            return;
          }
          Navigator.pop(
            context,
            SmartCareTreatmentRequest(
              treatmentReason: _reason.text.trim(),
              treatmentDescription: _description.text.trim(),
              medicationName: _nullable(_medication.text),
              dosage: _nullable(_dosage.text),
              administrationRoute: _nullable(_route.text),
              frequency: _nullable(_frequency.text),
              startedOn: _startedOn,
              endedOn: _endedOn,
              outcome: _nullable(_outcome.text),
              notes: _nullable(_notes.text),
              administeredBy: _nullable(_administeredBy.text),
            ),
          );
        },
        child: const Text('Save treatment'),
      ),
    ],
  );
}

class _VeterinaryVisitForm extends StatefulWidget {
  const _VeterinaryVisitForm({required this.records});

  final List<SmartCareHealthRecord> records;

  @override
  State<_VeterinaryVisitForm> createState() => _VeterinaryVisitFormState();
}

class _VeterinaryVisitFormState extends State<_VeterinaryVisitForm> {
  final _formKey = GlobalKey<FormState>();
  final _veterinarian = TextEditingController();
  final _practice = TextEditingController();
  final _reason = TextEditingController();
  final _notes = TextEditingController();
  final _findings = TextEditingController();
  final _recommendations = TextEditingController();
  DateTime _visitedOn = _today();
  DateTime? _followUpOn;
  final Set<int> _relatedRecordIds = {};

  @override
  void dispose() {
    _veterinarian.dispose();
    _practice.dispose();
    _reason.dispose();
    _notes.dispose();
    _findings.dispose();
    _recommendations.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add veterinary visit'),
    content: SizedBox(
      width: 540,
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _textField(controller: _veterinarian, label: 'Veterinarian'),
              _textField(controller: _practice, label: 'Practice'),
              _textField(
                controller: _reason,
                label: 'Reason for visit',
                required: true,
                maxLines: 2,
              ),
              _DatePickerField(
                label: 'Visit date',
                value: _visitedOn,
                required: true,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _visitedOn = value);
                  }
                },
              ),
              _DatePickerField(
                label: 'Follow-up date',
                value: _followUpOn,
                onChanged: (value) => setState(() => _followUpOn = value),
              ),
              if (_followUpOn != null && _followUpOn!.isBefore(_visitedOn))
                const _DateValidationText(
                  'Follow-up date cannot be before the visit date.',
                ),
              _textField(
                controller: _notes,
                label: 'Clinical notes',
                maxLines: 3,
              ),
              _textField(controller: _findings, label: 'Findings', maxLines: 3),
              _textField(
                controller: _recommendations,
                label: 'Recommendations',
                maxLines: 3,
              ),
              if (widget.records.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Related health records'),
                ),
                ...widget.records.map(
                  (record) => CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(record.title),
                    subtitle: Text(
                      'Record #${record.recordId} · ${record.recordType}',
                    ),
                    value: _relatedRecordIds.contains(record.recordId),
                    onChanged: (selected) => setState(() {
                      if (selected == true) {
                        _relatedRecordIds.add(record.recordId);
                      } else {
                        _relatedRecordIds.remove(record.recordId);
                      }
                    }),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('smartCare.vetVisit.save'),
        onPressed: () {
          if (!_formKey.currentState!.validate() ||
              (_followUpOn != null && _followUpOn!.isBefore(_visitedOn))) {
            return;
          }
          Navigator.pop(
            context,
            SmartCareVeterinaryVisitRequest(
              veterinarianName: _nullable(_veterinarian.text),
              practiceName: _nullable(_practice.text),
              visitReason: _reason.text.trim(),
              clinicalNotes: _nullable(_notes.text),
              findings: _nullable(_findings.text),
              recommendations: _nullable(_recommendations.text),
              visitedOn: _visitedOn,
              followUpOn: _followUpOn,
              relatedRecordIds: _relatedRecordIds.toList()..sort(),
            ),
          );
        },
        child: const Text('Save visit'),
      ),
    ],
  );
}

class _ReminderForm extends StatefulWidget {
  const _ReminderForm({this.reminder, this.relatedRecordId});

  final SmartCareReminder? reminder;
  final int? relatedRecordId;

  @override
  State<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<_ReminderForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _details;
  late String _type;
  late DateTime _dueAt;

  static const _types = [
    'VACCINATION',
    'MEDICATION',
    'TREATMENT_FOLLOW_UP',
    'VETERINARY_APPOINTMENT',
    'HEALTH_REVIEW',
  ];

  @override
  void initState() {
    super.initState();
    final reminder = widget.reminder;
    _title = TextEditingController(text: reminder?.title ?? '');
    _details = TextEditingController(text: reminder?.details ?? '');
    _type = reminder?.reminderType ?? 'HEALTH_REVIEW';
    _dueAt =
        reminder?.dueAt.toLocal() ??
        DateTime.now().add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.reminder == null ? 'Create reminder' : 'Edit reminder'),
    content: SizedBox(
      width: 480,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              key: const Key('smartCare.reminder.type'),
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Reminder type'),
              items: _types
                  .map(
                    (type) => DropdownMenuItem(
                      value: type,
                      child: Text(_reminderTypeLabel(type)),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) => setState(() {
                if (value != null) {
                  _type = value;
                }
              }),
            ),
            _textField(
              controller: _title,
              label: 'Reminder title',
              required: true,
              maxLength: 180,
            ),
            _textField(controller: _details, label: 'Details', maxLines: 2),
            _DateTimePickerField(
              value: _dueAt,
              onChanged: (value) => setState(() => _dueAt = value),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('smartCare.reminder.save'),
        onPressed: () {
          if (!_formKey.currentState!.validate()) {
            return;
          }
          final request = widget.reminder == null
              ? SmartCareReminderRequest(
                  reminderType: _type,
                  title: _title.text.trim(),
                  details: _nullable(_details.text),
                  dueAt: _dueAt,
                  relatedRecordId: widget.relatedRecordId,
                )
              : SmartCareReminderUpdateRequest(
                  reminderType: _type,
                  title: _title.text.trim(),
                  details: _nullable(_details.text),
                  dueAt: _dueAt,
                );
          Navigator.pop(context, request);
        },
        child: const Text('Save reminder'),
      ),
    ],
  );
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.required = false,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool required;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: Row(
        children: [
          Expanded(
            child: Text(
              value == null ? 'Not set' : _dateLabel(value!),
              key: Key('smartCare.date.$label'),
            ),
          ),
          IconButton(
            tooltip: 'Choose $label',
            onPressed: () async {
              final now = DateTime.now();
              final selected = await showDatePicker(
                context: context,
                initialDate: value ?? now,
                firstDate: DateTime(1900),
                lastDate: DateTime(2100),
              );
              if (selected != null) {
                onChanged(selected);
              }
            },
            icon: const Icon(Icons.calendar_today_outlined),
          ),
          if (!required && value != null)
            IconButton(
              tooltip: 'Clear $label',
              onPressed: () => onChanged(null),
              icon: const Icon(Icons.clear),
            ),
        ],
      ),
    ),
  );
}

class _DateTimePickerField extends StatelessWidget {
  const _DateTimePickerField({required this.value, required this.onChanged});

  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: InputDecorator(
      decoration: const InputDecoration(labelText: 'Due date and time'),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_dateLabel(value)} ${_timeLabel(value)}',
              key: const Key('smartCare.reminder.dueAt'),
            ),
          ),
          IconButton(
            tooltip: 'Choose due date',
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: value,
                firstDate: DateTime(1900),
                lastDate: DateTime(2100),
              );
              if (date == null || !context.mounted) {
                return;
              }
              final time = await showTimePicker(
                context: context,
                initialTime: TimeOfDay.fromDateTime(value),
              );
              if (time != null) {
                onChanged(
                  DateTime(
                    date.year,
                    date.month,
                    date.day,
                    time.hour,
                    time.minute,
                  ),
                );
              } else {
                onChanged(
                  DateTime(
                    date.year,
                    date.month,
                    date.day,
                    value.hour,
                    value.minute,
                  ),
                );
              }
            },
            icon: const Icon(Icons.edit_calendar_outlined),
          ),
        ],
      ),
    ),
  );
}

class _DateValidationText extends StatelessWidget {
  const _DateValidationText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}

Widget _textField({
  required TextEditingController controller,
  required String label,
  bool required = false,
  int? maxLength,
  int maxLines = 1,
  String? helperText,
}) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: TextFormField(
    controller: controller,
    key: Key('smartCare.field.${label.toLowerCase().replaceAll(' ', '.')}'),
    maxLength: maxLength,
    maxLines: maxLines,
    decoration: InputDecoration(labelText: label, helperText: helperText),
    validator: required
        ? (value) => value == null || value.trim().isEmpty
              ? '$label is required.'
              : null
        : null,
  ),
);

String? _nullable(String value) => value.trim().isEmpty ? null : value.trim();

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

String _dateLabel(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _timeLabel(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';

String _reminderTypeLabel(String type) => switch (type) {
  'VACCINATION' => 'Vaccination',
  'MEDICATION' => 'Medication',
  'TREATMENT_FOLLOW_UP' => 'Treatment follow-up',
  'VETERINARY_APPOINTMENT' => 'Veterinary appointment',
  'HEALTH_REVIEW' => 'Health review',
  _ => type,
};
