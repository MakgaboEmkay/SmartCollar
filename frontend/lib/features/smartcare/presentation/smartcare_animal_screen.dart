import 'dart:async';

import 'package:flutter/material.dart';

import '../../farms/data/farm_api_client.dart';
import '../../herd_guardian/data/herd_guardian_api_client.dart';
import '../../monitoring/data/monitoring_models.dart';
import '../application/smartcare_controller.dart';
import '../data/smartcare_api_client.dart';
import '../data/smartcare_models.dart';
import 'smartcare_forms.dart';
import 'smartcare_record_links_screen.dart';

class SmartCareAnimalScreen extends StatefulWidget {
  const SmartCareAnimalScreen({
    required this.farmId,
    required this.animal,
    required this.farmApiClient,
    required this.apiClient,
    required this.herdGuardianApiClient,
    required this.currentUserId,
    required this.onDataChanged,
    super.key,
  });

  final int farmId;
  final AnimalResponse animal;
  final FarmApiClient farmApiClient;
  final SmartCareApiClient apiClient;
  final HerdGuardianApiClient herdGuardianApiClient;
  final int Function() currentUserId;
  final Future<void> Function() onDataChanged;

  @override
  State<SmartCareAnimalScreen> createState() => _SmartCareAnimalScreenState();
}

class _SmartCareAnimalScreenState extends State<SmartCareAnimalScreen> {
  late final SmartCareAnimalController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SmartCareAnimalController(
      farmId: widget.farmId,
      animal: widget.animal,
      farmApiClient: widget.farmApiClient,
      apiClient: widget.apiClient,
      herdGuardianApiClient: widget.herdGuardianApiClient,
      currentUserId: widget.currentUserId,
    );
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('${widget.animal.name} · SmartCare'),
      actions: [
        IconButton(
          key: const Key('smartCare.animal.refresh'),
          tooltip: 'Refresh animal health records',
          onPressed: _controller.isLoading
              ? null
              : () => unawaited(_controller.refresh()),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => _buildBody(context),
    ),
  );

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading &&
        _controller.currentMember == null &&
        _controller.profile == null &&
        _controller.healthRecords.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(key: Key('smartCare.animal.loading')),
      );
    }

    return RefreshIndicator(
      onRefresh: _controller.refresh,
      child: ListView(
        key: const Key('smartCare.animal.scroll'),
        padding: const EdgeInsets.all(20),
        children: [
          if (_controller.isLoading) const LinearProgressIndicator(),
          if (_controller.failureMessage != null)
            _FailureBanner(
              message: _controller.failureMessage!,
              onRetry: () => unawaited(_controller.refresh()),
            ),
          _animalHeader(context),
          const SizedBox(height: 12),
          _profileSection(context),
          const SizedBox(height: 12),
          _healthRecordsSection(context),
          const SizedBox(height: 12),
          _vaccinationsSection(context),
          const SizedBox(height: 12),
          _treatmentsSection(context),
          const SizedBox(height: 12),
          _veterinaryVisitsSection(context),
          const SizedBox(height: 12),
          _remindersSection(context),
        ],
      ),
    );
  }

  Widget _animalHeader(BuildContext context) {
    final theme = Theme.of(context);
    final animal = widget.animal;
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.pets_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(animal.name, style: theme.textTheme.titleLarge),
                  Text(
                    '${animal.species}'
                    '${animal.breed == null ? '' : ' · ${animal.breed}'}'
                    '${animal.tagIdentifier == null ? '' : ' · Tag ${animal.tagIdentifier}'}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _controller.currentMember == null
                        ? 'Checking farm permissions…'
                        : _controller.canWrite
                        ? 'You can view and update health records.'
                        : 'Read-only access · contact a farm owner or staff member to make changes.',
                    key: const Key('smartCare.animal.permission'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileSection(BuildContext context) {
    final profile = _controller.profile;
    return _SectionCard(
      title: 'Health profile',
      icon: Icons.assignment_ind_outlined,
      action: _controller.canWrite
          ? TextButton.icon(
              key: const Key('smartCare.profile.edit'),
              onPressed: () => unawaited(_editProfile()),
              icon: Icon(profile == null ? Icons.add : Icons.edit_outlined),
              label: Text(profile == null ? 'Create profile' : 'Edit profile'),
            )
          : null,
      child: profile == null
          ? const _EmptyMessage(
              key: Key('smartCare.profile.empty'),
              text: 'No health profile is recorded. This does not indicate that the animal is healthy.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RecordLine(
                  label: 'Recorded status',
                  value: _healthStatus(profile.healthStatus),
                ),
                _RecordLine(
                  label: 'Health notes',
                  value: profile.healthNotes ?? 'Not recorded',
                ),
                _RecordLine(
                  label: 'Known allergies',
                  value: profile.knownAllergies ?? 'Not recorded',
                ),
                _RecordLine(
                  label: 'Health considerations',
                  value: profile.healthConsiderations ?? 'Not recorded',
                ),
                _RecordLine(
                  label: 'Last review',
                  value: _dateOnly(profile.lastReviewedAt),
                ),
                _RecordLine(
                  label: 'Next review',
                  value: _dateOnly(profile.nextReviewAt),
                ),
              ],
            ),
    );
  }

  Widget _healthRecordsSection(BuildContext context) => _SectionCard(
    title: 'Health record timeline',
    icon: Icons.history,
    action: _controller.canWrite
        ? TextButton.icon(
            key: const Key('smartCare.records.add'),
            onPressed: () => unawaited(_addHealthRecord()),
            icon: const Icon(Icons.add),
            label: const Text('Add note'),
          )
        : null,
    child: _controller.healthRecords.isEmpty
        ? const _EmptyMessage(
            key: Key('smartCare.records.empty'),
            text: 'No health records have been added.',
          )
        : Column(
            children: _controller.healthRecords
                .map(
                  (record) => ListTile(
                    key: Key('smartCare.record.${record.recordId}'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.article_outlined),
                    title: Text(record.title),
                    subtitle: Text(
                      '${record.recordType} · ${_dateOnly(record.occurredAt)}'
                      '${record.summary == null ? '' : '\n${record.summary}'}',
                    ),
                    isThreeLine: record.summary != null,
                    trailing: const Icon(Icons.link_outlined),
                    onTap: () => _openRecordLinks(record),
                  ),
                )
                .toList(growable: false),
          ),
  );

  Widget _vaccinationsSection(BuildContext context) => _SectionCard(
    title: 'Vaccinations',
    icon: Icons.vaccines_outlined,
    action: _controller.canWrite
        ? TextButton.icon(
            key: const Key('smartCare.vaccinations.add'),
            onPressed: () => unawaited(_addVaccination()),
            icon: const Icon(Icons.add),
            label: const Text('Record'),
          )
        : null,
    child: _controller.vaccinations.isEmpty
        ? const _EmptyMessage(
            key: Key('smartCare.vaccinations.empty'),
            text: 'No vaccination records have been added.',
          )
        : Column(
            children: _controller.vaccinations
                .map(
                  (vaccination) => ListTile(
                    key: Key('smartCare.vaccination.${vaccination.recordId}'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.medical_information_outlined),
                    title: Text(vaccination.vaccinationName),
                    subtitle: Text(
                      'Given ${_dateOnly(vaccination.administeredOn)} · '
                      '${_vaccineDueText(vaccination)}'
                      '${vaccination.administeredBy == null ? '' : ' · By ${vaccination.administeredBy}'}',
                    ),
                    isThreeLine: vaccination.notes != null,
                    trailing: _StatusPill(
                      label: _statusLabel(vaccination.nextDueStatus),
                      warning: vaccination.nextDueStatus == 'OVERDUE',
                    ),
                  ),
                )
                .toList(growable: false),
          ),
  );

  Widget _treatmentsSection(BuildContext context) => _SectionCard(
    title: 'Treatments and medications',
    icon: Icons.medical_services_outlined,
    action: _controller.canWrite
        ? TextButton.icon(
            key: const Key('smartCare.treatments.add'),
            onPressed: () => unawaited(_addTreatment()),
            icon: const Icon(Icons.add),
            label: const Text('Record treatment'),
          )
        : null,
    child: _controller.treatments.isEmpty
        ? const _EmptyMessage(
            key: Key('smartCare.treatments.empty'),
            text: 'No treatment records have been added.',
          )
        : Column(
            children: _controller.treatments
                .map(
                  (treatment) => _TreatmentCard(
                    treatment: treatment,
                    canWrite: _controller.canWrite,
                    onEdit: () => unawaited(_editTreatment(treatment)),
                    onShowRevisions: () =>
                        unawaited(_showTreatmentRevisions(treatment)),
                  ),
                )
                .toList(growable: false),
          ),
  );

  Widget _veterinaryVisitsSection(BuildContext context) => _SectionCard(
    title: 'Veterinary visits',
    icon: Icons.local_hospital_outlined,
    action: _controller.canWrite
        ? TextButton.icon(
            key: const Key('smartCare.vetVisits.add'),
            onPressed: () => unawaited(_addVeterinaryVisit()),
            icon: const Icon(Icons.add),
            label: const Text('Add visit'),
          )
        : null,
    child: _controller.veterinaryVisits.isEmpty
        ? const _EmptyMessage(
            key: Key('smartCare.vetVisits.empty'),
            text: 'No veterinary visits have been recorded.',
          )
        : Column(
            children: _controller.veterinaryVisits
                .map(
                  (visit) => ListTile(
                    key: Key('smartCare.vetVisit.${visit.recordId}'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_note_outlined),
                    title: Text(visit.visitReason),
                    subtitle: Text(
                      '${_dateOnly(visit.visitedOn)}'
                      '${visit.veterinarianName == null ? '' : ' · ${visit.veterinarianName}'}'
                      '${visit.practiceName == null ? '' : ' · ${visit.practiceName}'}'
                      '${visit.followUpOn == null ? '' : '\nFollow-up ${_dateOnly(visit.followUpOn)}'}',
                    ),
                    isThreeLine: visit.followUpOn != null,
                    trailing: visit.relatedRecordIds.isEmpty
                        ? null
                        : Tooltip(
                            message:
                                'Related records: ${visit.relatedRecordIds.join(', ')}',
                            child: const Icon(Icons.link_outlined),
                          ),
                  ),
                )
                .toList(growable: false),
          ),
  );

  Widget _remindersSection(BuildContext context) => _SectionCard(
    title: 'Health reminders',
    icon: Icons.notifications_active_outlined,
    action: _controller.canWrite
        ? TextButton.icon(
            key: const Key('smartCare.reminders.add'),
            onPressed: () => unawaited(_addReminder()),
            icon: const Icon(Icons.add),
            label: const Text('Create reminder'),
          )
        : null,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Reminders are saved in SmartCare. This screen does not send notifications.',
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String?>(
                key: const Key('smartCare.reminders.typeFilter'),
                initialValue: _controller.reminderTypeFilter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Type filter'),
                items: const [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All types'),
                  ),
                  DropdownMenuItem(
                    value: 'VACCINATION',
                    child: Text('Vaccination'),
                  ),
                  DropdownMenuItem(
                    value: 'MEDICATION',
                    child: Text('Medication'),
                  ),
                  DropdownMenuItem(
                    value: 'TREATMENT_FOLLOW_UP',
                    child: Text('Treatment follow-up'),
                  ),
                  DropdownMenuItem(
                    value: 'VETERINARY_APPOINTMENT',
                    child: Text('Veterinary appointment'),
                  ),
                  DropdownMenuItem(
                    value: 'HEALTH_REVIEW',
                    child: Text('Health review'),
                  ),
                ],
                onChanged: _controller.isLoading
                    ? null
                    : (value) => unawaited(
                        _controller.setReminderFilters(
                          type: value,
                          status: _controller.reminderStatusFilter,
                        ),
                      ),
              ),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String?>(
                key: const Key('smartCare.reminders.statusFilter'),
                initialValue: _controller.reminderStatusFilter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Status filter'),
                items: const [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All statuses'),
                  ),
                  DropdownMenuItem(value: 'PENDING', child: Text('Upcoming')),
                  DropdownMenuItem(value: 'OVERDUE', child: Text('Overdue')),
                  DropdownMenuItem(
                    value: 'COMPLETED',
                    child: Text('Completed'),
                  ),
                  DropdownMenuItem(
                    value: 'CANCELLED',
                    child: Text('Cancelled'),
                  ),
                ],
                onChanged: _controller.isLoading
                    ? null
                    : (value) => unawaited(
                        _controller.setReminderFilters(
                          type: _controller.reminderTypeFilter,
                          status: value,
                        ),
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_controller.reminders.isEmpty)
          const _EmptyMessage(
            key: Key('smartCare.reminders.empty'),
            text: 'No reminders match these filters.',
          )
        else
          ..._controller.reminders.map(
            (reminder) => _ReminderCard(
              reminder: reminder,
              canWrite: _controller.canWrite,
              onEdit: () => unawaited(_editReminder(reminder)),
              onComplete: () =>
                  unawaited(_changeReminderStatus(reminder, complete: true)),
              onCancel: () =>
                  unawaited(_changeReminderStatus(reminder, complete: false)),
            ),
          ),
      ],
    ),
  );

  Future<void> _editProfile() async {
    final request = await showHealthProfileEditor(
      context,
      profile: _controller.profile,
    );
    if (request == null) {
      return;
    }
    await _runAction(
      () => widget.apiClient.updateProfile(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        request: request,
      ),
      'Health profile saved.',
    );
  }

  Future<void> _addHealthRecord() async {
    final request = await showHealthRecordEditor(context);
    if (request == null) {
      return;
    }
    await _runAction(
      () => widget.apiClient.createHealthRecord(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        request: request,
      ),
      'Health record added.',
    );
  }

  Future<void> _addVaccination() async {
    final request = await showVaccinationEditor(context);
    if (request == null) {
      return;
    }
    await _runAction(
      () => widget.apiClient.createVaccination(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        request: request,
      ),
      'Vaccination recorded.',
    );
  }

  Future<void> _addTreatment() async {
    final request = await showTreatmentEditor(context);
    if (request == null) {
      return;
    }
    await _runAction(
      () => widget.apiClient.createTreatment(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        request: request,
      ),
      'Treatment recorded.',
    );
  }

  Future<void> _editTreatment(SmartCareTreatment treatment) async {
    final request = await showTreatmentEditor(context, treatment: treatment);
    if (request == null) {
      return;
    }
    await _runAction(
      () => widget.apiClient.updateTreatment(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        recordId: treatment.recordId,
        request: request,
      ),
      'Treatment updated. A revision was retained.',
    );
  }

  Future<void> _addVeterinaryVisit() async {
    final request = await showVeterinaryVisitEditor(
      context,
      records: _controller.healthRecords,
    );
    if (request == null) {
      return;
    }
    await _runAction(
      () => widget.apiClient.createVeterinaryVisit(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        request: request,
      ),
      'Veterinary visit recorded.',
    );
  }

  Future<void> _addReminder({int? relatedRecordId}) async {
    final result = await showReminderEditor(
      context,
      relatedRecordId: relatedRecordId,
    );
    if (result is! SmartCareReminderRequest) {
      return;
    }
    await _runAction(
      () => widget.apiClient.createReminder(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        request: result,
      ),
      'Reminder saved. No notification was sent.',
    );
  }

  Future<void> _editReminder(SmartCareReminder reminder) async {
    final result = await showReminderEditor(context, reminder: reminder);
    if (result is! SmartCareReminderUpdateRequest) {
      return;
    }
    await _runAction(
      () => widget.apiClient.updateReminder(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        reminderId: reminder.reminderId,
        request: result,
      ),
      'Reminder updated.',
    );
  }

  Future<void> _changeReminderStatus(
    SmartCareReminder reminder, {
    required bool complete,
  }) async {
    final action = complete ? 'mark as completed' : 'cancel';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirm reminder $action'),
        content: Text('Do you want to $action "${reminder.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep reminder'),
          ),
          FilledButton(
            key: Key(
              complete
                  ? 'smartCare.reminder.confirmComplete'
                  : 'smartCare.reminder.confirmCancel',
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(complete ? 'Complete' : 'Cancel reminder'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await _runAction(
      () => complete
          ? widget.apiClient.completeReminder(
              farmId: widget.farmId,
              animalId: widget.animal.id,
              reminderId: reminder.reminderId,
            )
          : widget.apiClient.cancelReminder(
              farmId: widget.farmId,
              animalId: widget.animal.id,
              reminderId: reminder.reminderId,
            ),
      complete ? 'Reminder completed.' : 'Reminder cancelled.',
    );
  }

  Future<void> _runAction<T>(
    Future<T> Function() action,
    String successMessage,
  ) async {
    try {
      await action();
      await _controller.refresh();
      await widget.onDataChanged();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } on SmartCareApiException catch (error) {
      _showError(error.message);
    } on FarmApiException catch (error) {
      _showError(error.message);
    }
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _showTreatmentRevisions(SmartCareTreatment treatment) async {
    try {
      final first = await widget.apiClient.listTreatmentRevisions(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        recordId: treatment.recordId,
        page: 0,
        size: 100,
      );
      final revisions = [...first.content];
      for (var page = 1; page < first.totalPages; page++) {
        final next = await widget.apiClient.listTreatmentRevisions(
          farmId: widget.farmId,
          animalId: widget.animal.id,
          recordId: treatment.recordId,
          page: page,
          size: 100,
        );
        revisions.addAll(next.content);
      }
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Treatment history · ${treatment.treatmentReason}'),
          content: SizedBox(
            width: 560,
            child: revisions.isEmpty
                ? const Text('No earlier treatment revisions are recorded.')
                : ListView(
                    shrinkWrap: true,
                    children: revisions
                        .map(
                          (revision) => ListTile(
                            title: Text('Revision ${revision.revisionNumber}'),
                            subtitle: SelectableText(
                              '${revision.changedAt == null ? '' : '${_dateOnly(revision.changedAt)} · '}${revision.previousValuesJson}',
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } on SmartCareApiException catch (error) {
      _showError(error.message);
    }
  }

  void _openRecordLinks(SmartCareHealthRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmartCareRecordLinksScreen(
          farmId: widget.farmId,
          animal: widget.animal,
          record: record,
          apiClient: widget.apiClient,
          herdGuardianApiClient: widget.herdGuardianApiClient,
          canWrite: _controller.canWrite,
          onDataChanged: widget.onDataChanged,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.action,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              ?action,
            ],
          ),
          const Divider(height: 24),
          child,
        ],
      ),
    ),
  );
}

class _RecordLine extends StatelessWidget {
  const _RecordLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 170,
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        Expanded(child: SelectableText(value)),
      ],
    ),
  );
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(text),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, this.warning = false});

  final String label;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Chip(
      label: Text(label),
      backgroundColor: warning
          ? scheme.errorContainer
          : scheme.secondaryContainer,
      labelStyle: TextStyle(
        color: warning ? scheme.onErrorContainer : scheme.onSecondaryContainer,
      ),
    );
  }
}

class _TreatmentCard extends StatelessWidget {
  const _TreatmentCard({
    required this.treatment,
    required this.canWrite,
    required this.onEdit,
    required this.onShowRevisions,
  });

  final SmartCareTreatment treatment;
  final bool canWrite;
  final VoidCallback onEdit;
  final VoidCallback onShowRevisions;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startedOn = treatment.startedOn.toLocal();
    final endedOn = treatment.endedOn?.toLocal();
    final isScheduled = startedOn.isAfter(today);
    final isEnded = endedOn != null && endedOn.isBefore(today);
    final scheduleLabel = isScheduled
        ? 'Scheduled by recorded start date'
        : isEnded
        ? 'Ended by recorded date'
        : 'Active by recorded dates';
    final warning = treatment.endedOn == null
        ? 'No end date recorded; check the treatment schedule with a veterinarian.'
        : isEnded
        ? 'The recorded end date has passed. Review with a veterinarian if treatment continues.'
        : null;

    return Card(
      key: Key('smartCare.treatment.${treatment.recordId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    treatment.treatmentReason,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (canWrite)
                  IconButton(
                    key: Key('smartCare.treatment.edit.${treatment.recordId}'),
                    tooltip: 'Edit treatment',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ),
            Text(treatment.treatmentDescription),
            const SizedBox(height: 4),
            Text(
              '${treatment.medicationName ?? 'Medication not recorded'} · '
              '$scheduleLabel · ${_dateOnly(treatment.startedOn)}'
              '${treatment.endedOn == null ? '' : ' – ${_dateOnly(treatment.endedOn)}'}',
            ),
            if (treatment.dosage != null)
              Text('Recorded dosage: ${treatment.dosage}'),
            if (treatment.administrationRoute != null)
              Text('Route: ${treatment.administrationRoute}'),
            if (treatment.frequency != null)
              Text('Frequency: ${treatment.frequency}'),
            if (treatment.outcome != null)
              Text('Recorded outcome: ${treatment.outcome}'),
            if (warning != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  warning,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: Key('smartCare.treatment.revisions.${treatment.recordId}'),
                onPressed: onShowRevisions,
                icon: const Icon(Icons.history),
                label: const Text('Revision history'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminder,
    required this.canWrite,
    required this.onEdit,
    required this.onComplete,
    required this.onCancel,
  });

  final SmartCareReminder reminder;
  final bool canWrite;
  final VoidCallback onEdit;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final overdue = reminder.status == 'OVERDUE';
    final terminal = const {'COMPLETED', 'CANCELLED'}.contains(reminder.status);
    return Card(
      key: Key('smartCare.reminder.${reminder.reminderId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    reminder.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                _StatusPill(
                  label: _statusLabel(reminder.status),
                  warning: overdue,
                ),
              ],
            ),
            Text(
              '${_reminderType(reminder.reminderType)} · Due ${_dateTime(reminder.dueAt)}',
            ),
            if (reminder.details != null) Text(reminder.details!),
            if (canWrite && !terminal)
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    key: Key('smartCare.reminder.edit.${reminder.reminderId}'),
                    onPressed: onEdit,
                    child: const Text('Edit'),
                  ),
                  TextButton(
                    key: Key(
                      'smartCare.reminder.complete.${reminder.reminderId}',
                    ),
                    onPressed: onComplete,
                    child: const Text('Complete'),
                  ),
                  TextButton(
                    key: Key(
                      'smartCare.reminder.cancel.${reminder.reminderId}',
                    ),
                    onPressed: onCancel,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _FailureBanner extends StatelessWidget {
  const _FailureBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('smartCare.animal.error'),
    child: ListTile(
      leading: const Icon(Icons.error_outline),
      title: const Text('Could not load all health records'),
      subtitle: Text(message),
      trailing: IconButton(
        key: const Key('smartCare.animal.retry'),
        tooltip: 'Retry loading',
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
      ),
    ),
  );
}

String _healthStatus(String status) => switch (status) {
  'NOT_RECORDED' => 'Not recorded',
  'REQUIRES_REVIEW' => 'Requires review',
  'UNDER_CARE' => 'Under care',
  'STABLE' => 'Recorded as stable',
  _ => status,
};

String _vaccineDueText(SmartCareVaccination vaccination) =>
    vaccination.nextDueOn == null
    ? 'No next due date recorded'
    : 'Next due ${_dateOnly(vaccination.nextDueOn)}';

String _statusLabel(String status) => switch (status) {
  'UPCOMING' || 'PENDING' => 'Upcoming',
  'OVERDUE' => 'Overdue',
  'NOT_SCHEDULED' => 'No due date',
  'COMPLETED' => 'Completed',
  'CANCELLED' => 'Cancelled',
  _ => status,
};

String _reminderType(String type) => switch (type) {
  'VACCINATION' => 'Vaccination',
  'MEDICATION' => 'Medication',
  'TREATMENT_FOLLOW_UP' => 'Treatment follow-up',
  'VETERINARY_APPOINTMENT' => 'Veterinary appointment',
  'HEALTH_REVIEW' => 'Health review',
  _ => type,
};

String _dateOnly(DateTime? date) {
  if (date == null) {
    return 'Not recorded';
  }
  final local = date.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

String _dateTime(DateTime date) {
  final local = date.toLocal();
  return '${_dateOnly(local)} ${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}
