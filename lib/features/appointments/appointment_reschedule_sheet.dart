/// The reschedule step for an appointment: pick the new date and time.
library;

import 'package:flutter/material.dart';

import '../../domain/models/appointment.dart';
import '../../ui/format/app_formats.dart';
import '../../ui/kit/app_sheet.dart';
import '../../ui/kit/list_row.dart';
import '../../ui/kit/primary_button.dart';
import '../../ui/kit/section_label.dart';
import '../../ui/theme/app_theme.dart';

/// Returns the new scheduled instant in local time, or null when dismissed.
Future<DateTime?> showAppointmentRescheduleSheet(
  BuildContext context, {
  required Appointment appointment,
  required DateTime Function() now,
  required String petLabel,
}) {
  return showAppSheet<DateTime>(
    context,
    (BuildContext _) => AppointmentRescheduleSheet(
      appointment: appointment,
      now: now,
      petLabel: petLabel,
    ),
  );
}

/// Sheet body. The repository cancels the old row and books the new one in one
/// transaction, so a half-rescheduled visit is impossible.
class AppointmentRescheduleSheet extends StatefulWidget {
  const AppointmentRescheduleSheet({
    super.key,
    required this.appointment,
    required this.now,
    required this.petLabel,
  });

  final Appointment appointment;
  final DateTime Function() now;
  final String petLabel;

  @override
  State<AppointmentRescheduleSheet> createState() =>
      _AppointmentRescheduleSheetState();
}

class _AppointmentRescheduleSheetState
    extends State<AppointmentRescheduleSheet> {
  late DateTime _date = widget.appointment.scheduledAt.toLocal();
  late TimeOfDay _time = TimeOfDay.fromDateTime(
    widget.appointment.scheduledAt.toLocal(),
  );

  String? _dateError;

  Future<void> _pickDate() async {
    final DateTime current = widget.now().toLocal();
    final DateTime today = DateTime(current.year, current.month, current.day);
    final DateTime limit = DateTime(today.year + 3, today.month, today.day);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today)
          ? today
          : (_date.isAfter(limit) ? limit : _date),
      firstDate: today,
      lastDate: limit,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _time = picked);
  }

  void _confirm() {
    final DateTime scheduledAt = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );
    if (!scheduledAt.isAfter(widget.now())) {
      setState(() => _dateError = 'Choose a date and time in the future.');
      return;
    }
    Navigator.of(context).pop(scheduledAt);
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetBody(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SectionLabel(
              'Reschedule visit',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            Text(
              '${widget.petLabel} · ${widget.appointment.purpose}',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.sm),
            ListRow(
              key: const ValueKey<String>('appointment-reschedule-date'),
              title: formatFullDate(_date),
              subtitle: 'Tap to change the date',
              leading: const Icon(
                Icons.calendar_today_outlined,
                color: AppColors.accent,
              ),
              trailing: const Icon(
                Icons.chevron_right,
                color: AppColors.secondary,
              ),
              onTap: _pickDate,
            ),
            ListRow(
              key: const ValueKey<String>('appointment-reschedule-time'),
              title: formatTimeOfDay(
                DateTime(2000, 1, 1, _time.hour, _time.minute),
              ),
              subtitle: 'Tap to change the time',
              leading: const Icon(Icons.schedule, color: AppColors.accent),
              trailing: const Icon(
                Icons.chevron_right,
                color: AppColors.secondary,
              ),
              showDivider: false,
              onTap: _pickTime,
            ),
            const SizedBox(height: AppSpacing.xl),
            if (_dateError case final String error) ...<Widget>[
              Text(
                error,
                style: AppTextStyles.caption.copyWith(color: AppColors.overdue),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            PrimaryButton(
              key: const ValueKey<String>('appointment-reschedule-confirm'),
              label: 'Reschedule visit',
              onPressed: _confirm,
            ),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: 'Keep as is',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
