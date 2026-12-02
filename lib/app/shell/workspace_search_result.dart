import 'package:flutter/material.dart';

import '../../features/appointments/appointment_actions_sheet.dart';
import '../../features/appointments/appointments_controller.dart';
import '../../features/journal/journal_controller.dart';
import '../../features/journal/journal_entry_sheet.dart';
import '../../features/pets/pet_routes.dart';
import '../../features/workspace/record_details.dart';
import '../../ui/kit/app_snack_bar.dart';
import '../app_services.dart';
import '../navigation_requests.dart';
import 'workspace_search.dart';

/// Look up the selected record again so a stale search result cannot open
/// another record with the same title or reopen a deleted one.
Future<void> openWorkspaceSearchResult(
  BuildContext context,
  AppServices services,
  WorkspaceSearchHit hit,
) async {
  try {
    switch (hit.kind) {
      case WorkspaceSearchKind.pet:
        final pet = await services.pets.findById(hit.id);
        if (pet != null && context.mounted) {
          await PetRoutes.open(context, pet.id);
          return;
        }
      case WorkspaceSearchKind.appointment:
        final visit = await services.appointments.findById(hit.id);
        if (visit != null && context.mounted) {
          final controller = AppointmentsController(services);
          try {
            final result = await showAppointmentActionsSheet(
              context,
              appointment: visit,
              controller: controller,
            );
            if (result != null) {
              NavigationRequests.bumpHousehold();
              if (context.mounted) showAppSnack(context, result.message);
            }
          } finally {
            controller.dispose();
          }
          return;
        }
      case WorkspaceSearchKind.journal:
        final entry = await services.journal.findById(hit.id);
        if (entry != null && context.mounted) {
          final controller = JournalController(services);
          try {
            final result = await showJournalEntryEditSheet(
              context,
              entry: entry,
              controller: controller,
            );
            if (result != null) {
              NavigationRequests.bumpHousehold();
              if (context.mounted) {
                showAppSnack(
                  context,
                  result == JournalEntrySheetResult.deleted
                      ? 'Entry deleted.'
                      : 'Entry updated.',
                );
              }
            }
          } finally {
            controller.dispose();
          }
          return;
        }
      case WorkspaceSearchKind.vaccination:
      case WorkspaceSearchKind.record:
        final petId = hit.petId;
        if (petId == null) break;
        final pet = await services.pets.findById(petId);
        if (pet == null || !context.mounted) break;
        if (hit.kind == WorkspaceSearchKind.vaccination) {
          final doses = await services.vaccinations.listForPet(petId);
          final dose = doses.where((item) => item.id == hit.id).firstOrNull;
          if (dose != null && context.mounted) {
            await showVaccinationDetails(context, pet, dose);
            return;
          }
        } else {
          final notes = await services.healthRecords.listForPet(petId);
          final note = notes.where((item) => item.id == hit.id).firstOrNull;
          if (note != null && context.mounted) {
            await showHealthRecordDetails(context, pet, note);
            return;
          }
        }
    }
    if (context.mounted) {
      showAppSnack(context, 'This result is no longer available.');
    }
  } catch (_) {
    if (context.mounted) {
      showAppSnack(context, 'Could not open this result. Try searching again.');
    }
  }
}
