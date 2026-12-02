import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../data/pet_photos.dart';
import '../../ui/kit/app_snack_bar.dart';
import '../../app/app_services.dart';
import '../../app/navigation_requests.dart';
import '../../domain/models/health_record.dart';
import '../../domain/models/pet.dart';
import '../../domain/models/vaccination.dart';
import '../../domain/rules/calendar.dart';
import '../../domain/rules/vaccination_due.dart';
import '../../ui/format/app_formats.dart';
import '../../ui/kit/empty_state.dart';
import '../../ui/kit/primary_button.dart';
import '../../ui/kit/workspace_table.dart';
import '../../ui/layout/adaptive_layout.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/theme/status_style.dart';
import '../pets/forms/health_record_form_sheet.dart';
import '../pets/forms/pet_form_sheet.dart';
import '../pets/forms/vaccination_form_sheet.dart';
import '../pets/pet_chooser_sheet.dart';
import '../pets/pet_routes.dart';
import 'record_details.dart';

enum HouseholdWorkspaceKind { pets, vaccinations, records }

class HouseholdWorkspace extends StatefulWidget {
  const HouseholdWorkspace(this.kind, {super.key});

  final HouseholdWorkspaceKind kind;

  @override
  State<HouseholdWorkspace> createState() => _HouseholdWorkspaceState();
}

class _HouseholdWorkspaceState extends State<HouseholdWorkspace> {
  late AppServices _services;
  Future<List<_PetHistory>>? _data;
  bool _active = false;

  @override
  void initState() {
    super.initState();
    NavigationRequests.householdRevision.addListener(_refreshActive);
  }

  void _refreshActive() {
    if (_active) _refresh();
  }

  @override
  void dispose() {
    NavigationRequests.householdRevision.removeListener(_refreshActive);
    super.dispose();
  }

  String _query = '';
  String? _species;
  String? _vaccine;
  int? _pet;
  VaccinationDueStatus? _status;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _services = AppScope.of(context);
    final active = TickerMode.valuesOf(context).enabled;
    if (_data == null || (active && !_active)) _data = _load();
    _active = active;
  }

  Future<List<_PetHistory>> _load() async {
    final List<Pet> pets = await _services.pets.list();
    return Future.wait(
      pets.map(
        (pet) async => _PetHistory(
          pet,
          widget.kind == HouseholdWorkspaceKind.records
              ? const <Vaccination>[]
              : (await _services.vaccinations.listForPet(pet.id)).toList(),
          widget.kind == HouseholdWorkspaceKind.records
              ? await _services.healthRecords.listForPet(pet.id)
              : const <HealthRecord>[],
        ),
      ),
    );
  }

  void _refresh() {
    final pending = _load();
    setState(() {
      _data = pending;
    });
  }

  bool _deleting = false;
  int _sortColumn = 0;
  bool get _ascending =>
      _sortAscending ?? widget.kind == HouseholdWorkspaceKind.pets;
  bool? _sortAscending;

  void _sort(int index, bool ascending) => setState(() {
    _sortColumn = index;
    _sortAscending = ascending;
  });

  Future<void> _deletePet(Pet pet) async {
    if (_deleting) return;
    setState(() => _deleting = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Delete ${pet.name}?'),
          content: const Text(
            'This deletes the pet’s journal entries, vaccinations and health records. Appointments stay in the household.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep pet'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete pet'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await _services.pets.delete(pet.id);
      if (mounted && _pet == pet.id) setState(() => _pet = null);
      NavigationRequests.bumpHousehold();
      await PetPhotos().deleteOwned(pet.photoPath);
      if (mounted) showAppSnack(context, '${pet.name} deleted.');
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Could not finish removing this pet. Refresh to check the household.',
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _add([Pet? pet, Vaccination? previousDose]) async {
    try {
      await _openForm(pet, previousDose);
    } catch (_) {
      if (mounted) {
        showAppSnack(context, 'Could not open this form. Try again.');
      }
    }
  }

  Future<void> _openForm(Pet? pet, Vaccination? previousDose) async {
    if (widget.kind == HouseholdWorkspaceKind.pets) {
      if (await showPetForm(context, services: _services, existing: pet) ==
              true &&
          mounted) {
        NavigationRequests.bumpHousehold();
      }
      return;
    }
    final Pet? chosen =
        pet ??
        await showPetChooserSheet(
          context,
          services: _services,
          title: 'Choose a pet',
        );
    if (chosen == null || !mounted) return;
    final bool? saved;
    if (widget.kind == HouseholdWorkspaceKind.vaccinations) {
      final types = await _services.vaccineTypes.list();
      if (!mounted) return;
      saved = await showVaccinationForm(
        context,
        services: _services,
        petId: chosen.id,
        vaccineTypes: types,
        previousDose: previousDose,
      );
    } else {
      saved = await showHealthRecordForm(
        context,
        services: _services,
        petId: chosen.id,
      );
    }
    if (saved == true && mounted) NavigationRequests.bumpHousehold();
  }

  Widget _filter<T>(
    String label,
    String all,
    T? value,
    Map<T, String> options,
    ValueChanged<T?> changed,
  ) => SizedBox(
    width: 165,
    child: InputDecorator(
      decoration: InputDecoration(labelText: label, isDense: true),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isDense: true,
          isExpanded: true,
          value: options.containsKey(value) ? value : null,
          items: [
            DropdownMenuItem<T>(child: Text(all)),
            for (final item in options.entries)
              DropdownMenuItem<T>(
                value: item.key,
                child: Text(item.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: changed,
        ),
      ),
    ),
  );

  bool _matches(Iterable<String?> fields) => fields
      .whereType<String>()
      .join(' ')
      .toLowerCase()
      .contains(_query.trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final label = switch (kind) {
      HouseholdWorkspaceKind.pets => 'Add pet',
      HouseholdWorkspaceKind.vaccinations => 'Add vaccination',
      HouseholdWorkspaceKind.records => 'Add record',
    };
    return PageContent(
      child: FutureBuilder<List<_PetHistory>>(
        future: _data,
        builder: (context, snapshot) {
          if (!snapshot.hasData &&
              snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: EmptyState(
                icon: Icons.error_outline,
                title: 'Could not load this page',
                message: 'Try loading the household again.',
                action: SecondaryButton(
                  label: 'Try again',
                  onPressed: _refresh,
                ),
              ),
            );
          }
          final history = snapshot.data!;
          final species = {
            for (final item in history) item.pet.species: item.pet.species,
          };
          final vaccines = {
            for (final item in history)
              for (final dose in item.doses) dose.vaccineName: dose.vaccineName,
          };
          final sortedPets = history.toList()
            ..sort(
              (a, b) =>
                  a.pet.name.toLowerCase().compareTo(b.pet.name.toLowerCase()),
            );
          final petFilter = history.any((item) => item.pet.id == _pet)
              ? _pet
              : null;
          final speciesFilter = species.containsKey(_species) ? _species : null;
          final vaccineFilter = vaccines.containsKey(_vaccine)
              ? _vaccine
              : null;
          final latestIds = {
            for (final item in history)
              for (final dose in currentDoses(item.doses)) dose.id,
          };
          final visible = sortedPets.where(
            (item) => petFilter == null || item.pet.id == petFilter,
          );
          final records =
              [
                for (final item in visible)
                  for (final record in item.records)
                    if (_matches([
                      item.pet.name,
                      record.condition,
                      record.diagnosis,
                      record.treatment,
                      record.prescribedMedication,
                      record.vetName,
                    ]))
                      (pet: item.pet, record: record),
              ]..sort(
                (a, b) =>
                    _order(a.record.recordedOn.compareTo(b.record.recordedOn)),
              );
          final doses =
              [
                for (final item in visible)
                  for (final dose in item.doses)
                    if ((vaccineFilter == null ||
                            dose.vaccineName == vaccineFilter) &&
                        _matches([
                          item.pet.name,
                          dose.vaccineName,
                          dose.vetName,
                        ]))
                      (
                        pet: item.pet,
                        dose: dose,
                        status: latestIds.contains(dose.id)
                            ? _due(dose.nextDueDate)
                            : null,
                      ),
              ]..sort(
                (a, b) => _order(
                  a.dose.vaccinationDate.compareTo(b.dose.vaccinationDate),
                ),
              );
          final petRows =
              visible
                  .where(
                    (item) =>
                        (speciesFilter == null ||
                            item.pet.species == speciesFilter) &&
                        (_status == null || _petStatus(item) == _status) &&
                        _matches([
                          item.pet.name,
                          item.pet.species,
                          item.pet.breed,
                        ]),
                  )
                  .toList()
                ..sort(
                  (a, b) => _order(switch (_sortColumn) {
                    1 => a.pet.speciesLabel.compareTo(b.pet.speciesLabel),
                    2 => b.pet.dateOfBirth.compareTo(a.pet.dateOfBirth),
                    3 => a.pet.weightKg.compareTo(b.pet.weightKg),
                    4 => _petStatus(
                      a,
                    ).severity.compareTo(_petStatus(b).severity),
                    _ => a.pet.name.toLowerCase().compareTo(
                      b.pet.name.toLowerCase(),
                    ),
                  }),
                );
          final (columns, rows) = switch (kind) {
            HouseholdWorkspaceKind.pets => (
              _columns(['Name', 'Species', 'Age', 'Weight', 'Due', 'Actions']),
              petRows
                  .map(
                    (item) => DataRow(
                      cells: [
                        DataCell(
                          Text(item.pet.name),
                          onTap: () async {
                            await PetRoutes.open(context, item.pet.id);
                            if (mounted) _refresh();
                          },
                        ),
                        DataCell(Text(item.pet.speciesLabel)),
                        DataCell(
                          Text(
                            ageLabel(item.pet.dateOfBirth, _services.today()),
                          ),
                        ),
                        DataCell(
                          Text(
                            _services.settings.formatWeight(item.pet.weightKg),
                          ),
                        ),
                        DataCell(_badge(_petStatus(item))),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: () => _add(item.pet),
                                child: const Text('Edit'),
                              ),
                              IconButton(
                                onPressed: _deleting
                                    ? null
                                    : () => _deletePet(item.pet),
                                tooltip: 'Delete ${item.pet.name}',
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
            HouseholdWorkspaceKind.vaccinations => (
              _columns([
                'Pet',
                'Vaccine',
                'Given',
                'Next due',
                'Status',
                'Vet',
                'Actions',
              ]),
              doses
                  .where((row) => _status == null || row.status == _status)
                  .map(
                    (row) => DataRow(
                      cells: [
                        DataCell(Text(row.pet.name)),
                        DataCell(
                          Text(row.dose.vaccineName),
                          onTap: () => showVaccinationDetails(
                            context,
                            row.pet,
                            row.dose,
                          ),
                        ),
                        DataCell(
                          Text(formatFullDate(row.dose.vaccinationDate)),
                        ),
                        DataCell(
                          Text(
                            row.dose.nextDueDate == null
                                ? '—'
                                : formatFullDate(row.dose.nextDueDate!),
                          ),
                        ),
                        DataCell(
                          row.status == null
                              ? const Text('Previous dose')
                              : _badge(row.status!),
                        ),
                        DataCell(Text(row.dose.vetName ?? '—')),
                        DataCell(
                          TextButton(
                            onPressed: () => _add(row.pet, row.dose),
                            child: const Text('Add dose'),
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
            HouseholdWorkspaceKind.records => (
              _columns(['Date', 'Pet', 'Note', 'Vet', 'Treatment']),
              records
                  .map(
                    (row) => DataRow(
                      cells: [
                        DataCell(Text(formatFullDate(row.record.recordedOn))),
                        DataCell(Text(row.pet.name)),
                        DataCell(
                          _cell(row.record.title),
                          onTap: () => showHealthRecordDetails(
                            context,
                            row.pet,
                            row.record,
                          ),
                        ),
                        DataCell(Text(row.record.vetName ?? '—')),
                        DataCell(_cell(row.record.treatment ?? '—')),
                      ],
                    ),
                  )
                  .toList(),
            ),
          };
          return ListView(
            padding: EdgeInsets.all(AppLayout.pageGutter(context)),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 218,
                    child: TextFormField(
                      initialValue: _query,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: const InputDecoration(
                        labelText: 'Search',
                        isDense: true,
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  if (kind == HouseholdWorkspaceKind.pets)
                    _filter(
                      'Species',
                      'All species',
                      _species,
                      species,
                      (value) => setState(() => _species = value),
                    ),
                  if (kind != HouseholdWorkspaceKind.records)
                    _filter('Status', 'Any status', _status, {
                      for (final status in VaccinationDueStatus.values)
                        status: status.label,
                    }, (value) => setState(() => _status = value)),
                  if (kind == HouseholdWorkspaceKind.vaccinations)
                    _filter(
                      'Vaccine',
                      'All vaccines',
                      _vaccine,
                      vaccines,
                      (value) => setState(() => _vaccine = value),
                    ),
                  _filter('Pet', 'All pets', _pet, {
                    for (final item in sortedPets) item.pet.id: item.pet.name,
                  }, (value) => setState(() => _pet = value)),
                  FilledButton.icon(
                    onPressed: _add,
                    icon: const Icon(Icons.add),
                    label: Text(label),
                  ),
                  IconButton(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Refresh',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                '${rows.length} shown${kind == HouseholdWorkspaceKind.records ? ' · Append-only' : ''}',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              if (rows.isEmpty)
                const EmptyState(
                  icon: Icons.search_off,
                  title: 'Nothing to show',
                  message:
                      'Change the filters or add an item to your household.',
                )
              else
                WorkspaceTable(
                  columns: columns,
                  rows: rows,
                  sortColumnIndex: _effectiveSortColumn,
                  sortAscending: _ascending,
                ),
            ],
          );
        },
      ),
    );
  }

  int _order(int value) => _ascending ? value : -value;

  int get _effectiveSortColumn =>
      widget.kind == HouseholdWorkspaceKind.vaccinations ? 2 : _sortColumn;

  List<DataColumn> _columns(List<String> labels) => [
    for (final (index, label) in labels.indexed)
      DataColumn(
        label: Text(label),
        onSort: switch (widget.kind) {
          HouseholdWorkspaceKind.pets when index < 5 => _sort,
          HouseholdWorkspaceKind.records when index == 0 => _sort,
          HouseholdWorkspaceKind.vaccinations when index == 2 => _sort,
          _ => null,
        },
      ),
  ];

  VaccinationDueStatus _due(DateTime? date) => vaccinationDueStatus(
    date,
    _services.today(),
    windowDays: _services.settings.dueSoonWindowDays,
  );

  VaccinationDueStatus _petStatus(_PetHistory item) => petVaccinationDueStatus(
    item.doses,
    _services.today(),
    windowDays: _services.settings.dueSoonWindowDays,
  );

  Widget _badge(VaccinationDueStatus status) {
    final palette = vaccinationStatusPalette(status);
    return WorkspaceStatus(
      status.label,
      foreground: palette.foreground,
      background: palette.background,
    );
  }
}

Widget _cell(String text) => ConstrainedBox(
  constraints: const BoxConstraints(maxWidth: 300),
  child: Tooltip(
    message: text,
    child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
  ),
);

class _PetHistory {
  const _PetHistory(this.pet, this.doses, this.records);
  final Pet pet;
  final List<Vaccination> doses;
  final List<HealthRecord> records;
}
