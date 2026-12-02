import 'package:flutter/material.dart';

import '../../domain/models/health_record.dart';
import '../../domain/models/pet.dart';
import '../../domain/models/vaccination.dart';
import '../../ui/format/app_formats.dart';
import '../../ui/theme/app_theme.dart';

Future<void> showHealthRecordDetails(
  BuildContext context,
  Pet pet,
  HealthRecord record,
) => _showDetails(context, record.title, pet, [
  ('Date', formatFullDate(record.recordedOn)),
  ('Condition', record.condition),
  ('Diagnosis', record.diagnosis),
  ('Vet', record.vetName),
  ('Treatment', record.treatment),
  ('Medication', record.prescribedMedication),
]);

Future<void> showVaccinationDetails(
  BuildContext context,
  Pet pet,
  Vaccination dose,
) => _showDetails(context, dose.vaccineName, pet, [
  ('Given', formatFullDate(dose.vaccinationDate)),
  (
    'Next due',
    dose.nextDueDate != null
        ? formatFullDate(dose.nextDueDate!)
        : 'Not tracked',
  ),
  ('Vet', dose.vetName),
]);

Future<void> _showDetails(
  BuildContext context,
  String title,
  Pet pet,
  List<(String, String?)> fields,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(pet.name),
            for (final (label, value) in fields)
              if (value != null && value.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: SelectableText('$label\n$value'),
                ),
          ],
        ),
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
