import 'package:flutter/material.dart';

import '../../domain/models/pet.dart';
import '../../ui/format/app_formats.dart';
import '../app_services.dart';

enum WorkspaceSearchKind {
  pet('Pets'),
  appointment('Appointments'),
  vaccination('Vaccinations'),
  record('Health records'),
  journal('Journal');

  const WorkspaceSearchKind(this.label);
  final String label;
}

class WorkspaceSearchHit {
  const WorkspaceSearchHit(
    this.kind,
    this.title,
    this.context,
    this.petId,
    this.id, [
    this.details = '',
  ]);

  final WorkspaceSearchKind kind;
  final String title;
  final String context;
  final int? petId;
  final int id;
  final String details;

  bool matches(String query) =>
      '$title $context $details ${kind.label}'.toLowerCase().contains(query);
}

Future<WorkspaceSearchHit?> showWorkspaceSearch(
  BuildContext context,
  AppServices services,
) => showDialog<WorkspaceSearchHit>(
  context: context,
  builder: (_) => _WorkspaceSearch(services: services),
);

class _WorkspaceSearch extends StatefulWidget {
  const _WorkspaceSearch({required this.services});
  final AppServices services;

  @override
  State<_WorkspaceSearch> createState() => _WorkspaceSearchState();
}

class _WorkspaceSearchState extends State<_WorkspaceSearch> {
  late Future<List<WorkspaceSearchHit>> _index = _load();
  String _query = '';

  Future<List<WorkspaceSearchHit>> _load() async {
    final services = widget.services;
    final pets = await services.pets.list();
    final names = {for (final pet in pets) pet.id: pet.name};
    final now = services.now();
    final upcoming = await services.appointments.listUpcoming(now: now);
    final past = await services.appointments.listHistory(now: now);
    final journal = await services.journal.listHousehold(limit: 2147483647);
    final histories = await Future.wait(pets.map(_history));
    return [
      for (final pet in pets)
        WorkspaceSearchHit(
          WorkspaceSearchKind.pet,
          pet.name,
          pet.speciesLabel,
          pet.id,
          pet.id,
        ),
      for (final visit in [...upcoming, ...past])
        WorkspaceSearchHit(
          WorkspaceSearchKind.appointment,
          visit.clinicName,
          '${names[visit.petId] ?? 'Household'} · ${formatDateTimeLabel(visit.scheduledAt)}',
          visit.petId,
          visit.id,
          '${visit.purpose} ${visit.status.label}',
        ),
      for (final history in histories) ...history,
      for (final entry in journal)
        WorkspaceSearchHit(
          WorkspaceSearchKind.journal,
          entry.title,
          '${names[entry.petId] ?? 'Pet'} · ${formatDateTimeLabel(entry.occurredAt)}',
          entry.petId,
          entry.id,
          entry.note ?? '',
        ),
    ];
  }

  Future<List<WorkspaceSearchHit>> _history(Pet pet) async {
    final services = widget.services;
    return [
      for (final dose in await services.vaccinations.listForPet(pet.id))
        WorkspaceSearchHit(
          WorkspaceSearchKind.vaccination,
          dose.vaccineName,
          '${pet.name} · ${formatFullDate(dose.vaccinationDate)}',
          pet.id,
          dose.id,
          dose.vetName ?? '',
        ),
      for (final note in await services.healthRecords.listForPet(pet.id))
        WorkspaceSearchHit(
          WorkspaceSearchKind.record,
          note.title,
          '${pet.name} · ${formatFullDate(note.recordedOn)}',
          pet.id,
          note.id,
          [
            note.diagnosis,
            note.treatment,
            note.prescribedMedication,
            note.vetName,
          ].whereType<String>().join(' '),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Search PetLog'),
    content: SizedBox(
      width: 520,
      height: 340,
      child: Column(
        children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Search household',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder(
              future: _index,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: () {
                        final pending = _load();
                        setState(() {
                          _index = pending;
                        });
                      },
                      child: const Text('Search unavailable. Try again.'),
                    ),
                  );
                }
                if (_query.isEmpty) {
                  return const Center(
                    child: Text(
                      'Search pets, visits, vaccinations, health records or journal entries.',
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final results = snapshot.data!
                    .where((item) => item.matches(_query))
                    .toList();
                if (results.isEmpty) {
                  return const Center(child: Text('No matching records.'));
                }
                return ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final item = results[index];
                    return ListTile(
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${item.kind.label} · ${item.context}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.pop(context, item),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  );
}
