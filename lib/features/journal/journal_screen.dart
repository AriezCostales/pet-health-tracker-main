/// The household journal feed: newest first, grouped by day, editable rows.
///
/// No quick-log chips here — the centre action owns creating entries. This
/// screen only reads and edits what already exists.
library;

import 'package:flutter/material.dart';

import '../../ui/kit/app_snack_bar.dart';

import '../../app/app_scope.dart';
import '../../app/navigation_requests.dart';
import '../../app/shell/app_shell.dart';
import '../../domain/models/journal_entry.dart';
import '../../ui/format/app_formats.dart';
import '../../ui/kit/workspace_panel.dart';
import '../../ui/kit/app_chip.dart';
import '../../ui/kit/empty_state.dart';
import '../../ui/kit/list_row.dart';
import '../../ui/kit/primary_button.dart';
import '../../ui/kit/section_label.dart';
import '../../ui/layout/adaptive_layout.dart';
import '../../ui/theme/app_theme.dart';
import 'journal_controller.dart';
import '../home/widgets/quick_log_form_sheet.dart';
import '../../ui/kit/app_card.dart';
import 'journal_day_groups.dart';
import 'journal_entry_sheet.dart';

/// Journal destination.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  JournalController? _controller;
  bool _branchActive = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell keeps every visited branch alive in an offstage TickerMode.
    // Reloading when this branch becomes active picks up entries created from
    // the centre action (or another tab) without losing scroll state.
    final bool active = TickerMode.valuesOf(context).enabled;
    if (_controller == null) {
      final JournalController controller = JournalController(
        AppScope.of(context),
      );
      _controller = controller;
      NavigationRequests.householdRevision.addListener(_onHouseholdWrite);
      _branchActive = active;
      if (active) {
        controller.load();
      }
      return;
    }
    if (active && !_branchActive) {
      _controller!.load();
    }
    _branchActive = active;
  }

  /// Another screen wrote something: refresh, but only while this branch is
  /// the visible one — an inactive branch reloads when it becomes active.
  void _onHouseholdWrite() {
    if (!mounted || !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _controller?.load();
  }

  @override
  void dispose() {
    NavigationRequests.householdRevision.removeListener(_onHouseholdWrite);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _openEditor(BuildContext context, JournalEntry entry) async {
    final JournalEntrySheetResult? result = await showJournalEntryEditSheet(
      context,
      entry: entry,
      controller: _controller!,
    );
    if (result == null || !context.mounted) {
      return;
    }
    final String message = result == JournalEntrySheetResult.deleted
        ? 'Entry deleted.'
        : 'Entry updated.';
    showAppSnack(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final JournalController controller = _controller!;
    return Scaffold(
      appBar:
          AppLayout.usesDesktopLayout(context) &&
              AppShellSelection.maybeOf(context) != null
          ? null
          : AppBar(title: const Text('Journal')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: controller,
          builder: (BuildContext context, Widget? child) => _JournalBody(
            controller: controller,
            onEdit: (JournalEntry entry) => _openEditor(context, entry),
          ),
        ),
      ),
    );
  }
}

class _JournalBody extends StatefulWidget {
  const _JournalBody({required this.controller, required this.onEdit});

  final JournalController controller;
  final ValueChanged<JournalEntry> onEdit;

  @override
  State<_JournalBody> createState() => _JournalBodyState();
}

class _JournalBodyState extends State<_JournalBody> {
  JournalController get controller => widget.controller;
  JournalKind? _kind;
  String _query = '';
  int? _draftPet;

  @override
  Widget build(BuildContext context) {
    if (controller.isLoading && controller.entries.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.accent),
      );
    }
    final String? error = controller.loadError;
    if (error != null && controller.entries.isEmpty) {
      return EmptyState(
        key: const ValueKey<String>('journal-error'),
        icon: Icons.cloud_off_outlined,
        title: 'Could not load the journal',
        message: error,
        action: SecondaryButton(label: 'Try again', onPressed: controller.load),
      );
    }
    final bool wide = AppLayout.usesDesktopLayout(context);
    final List<JournalEntry> entries = controller.visibleEntries
        .where(
          (entry) =>
              !wide ||
              ((_kind == null || entry.kind == _kind) &&
                  '${entry.title} ${entry.note ?? ''} ${controller.petNameFor(entry.petId)}'
                      .toLowerCase()
                      .contains(_query.trim().toLowerCase())),
        )
        .toList();
    final List<JournalDayGroup> groups = groupJournalEntriesByDay(
      entries,
      controller.localToday,
    );
    final bool showFilterColumn =
        wide &&
        MediaQuery.sizeOf(context).width >= 1500 &&
        controller.pets.isNotEmpty;
    final Widget petFilter = _JournalPetFilterRow(
      controller: controller,
      vertical: showFilterColumn,
    );
    final List<Widget> children = <Widget>[
      if (wide)
        Row(
          children: <Widget>[
            Expanded(
              child: showFilterColumn ? const SizedBox.shrink() : petFilter,
            ),
            const SizedBox(width: AppSpacing.sm),
            TextButton.icon(
              onPressed: controller.load,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        )
      else
        petFilter,
    ];
    if (wide) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!showFilterColumn)
                DropdownButton<JournalKind>(
                  value: _kind,
                  items: [
                    const DropdownMenuItem(child: Text('All kinds')),
                    for (final kind in JournalKind.values)
                      DropdownMenuItem(value: kind, child: Text(kind.label)),
                  ],
                  onChanged: (value) => setState(() => _kind = value),
                ),
              SizedBox(
                width: 210,
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    labelText: 'Search notes',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (entries.isEmpty) {
      final bool filtered = controller.petFilterId != null;
      children.add(
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.xxl,
            left: AppSpacing.md,
          ),
          child: EmptyState(
            key: ValueKey<String>(
              filtered ? 'journal-filter-empty' : 'journal-empty',
            ),
            icon: filtered
                ? Icons.filter_alt_off_outlined
                : Icons.menu_book_outlined,
            title: wide && (_kind != null || _query.isNotEmpty)
                ? 'No matching entries'
                : filtered
                ? 'Nothing for this pet'
                : 'No entries yet',
            message: filtered
                ? 'No journal entries for this pet yet — pick another pet or '
                      '“All pets”.'
                : 'Walks, feedings and notes appear here, newest first.',
          ),
        ),
      );
    }
    for (final JournalDayGroup group in groups) {
      if (!wide) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.md),
            child: SectionLabel(group.label),
          ),
        );
      }
      final List<Widget> rows = <Widget>[];
      for (int index = 0; index < group.entries.length; index++) {
        final JournalEntry entry = group.entries[index];
        rows.add(
          ListRow(
            key: ValueKey<String>('journal-row-${entry.id}'),
            title: entry.title,
            subtitle:
                '${controller.petNameFor(entry.petId)} · '
                '${formatTimeOfDay(entry.occurredAt)}',
            leading: _JournalKindIcon(kind: entry.kind),
            trailing: const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.secondary,
            ),
            showDivider: index < group.entries.length - 1,
            horizontalInset: AppSpacing.md,
            onTap: () => widget.onEdit(entry),
          ),
        );
      }
      if (wide) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: WorkspacePanel(
              title: group.label,
              child: Column(children: rows),
            ),
          ),
        );
      } else {
        children.addAll(rows);
      }
    }

    if (wide &&
        MediaQuery.sizeOf(context).width >= 1200 &&
        controller.pets.isNotEmpty) {
      final services = AppScope.of(context);
      final pet =
          controller.pets.where((pet) => pet.id == _draftPet).firstOrNull ??
          controller.pets.first;
      return PageContent(
        child: ListView(
          key: const ValueKey<String>('journal-list'),
          padding: EdgeInsets.all(AppLayout.pageGutter(context)),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showFilterColumn) ...[
                  SizedBox(
                    width: 160,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionLabel('Pets'),
                        petFilter,
                        const SectionLabel('Kinds'),
                        for (final kind in [null, ...JournalKind.values])
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.xs,
                            ),
                            child: AppChip(
                              label: kind?.label ?? 'All kinds',
                              selected: _kind == kind,
                              onTap: () => setState(() => _kind = kind),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                SizedBox(
                  width: 350,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButton<int>(
                          value: pet.id,
                          isExpanded: true,
                          items: [
                            for (final item in controller.pets)
                              DropdownMenuItem(
                                value: item.id,
                                child: Text(
                                  item.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (id) => setState(() => _draftPet = id),
                        ),
                        QuickLogForm(
                          key: ValueKey(pet.id),
                          pet: pet,
                          initialKind: JournalKind.values.first,
                          initialWhen: services.now().toLocal(),
                          onSave: services.journal.create,
                          onSaved: (_) {
                            NavigationRequests.bumpHousehold();
                            showAppSnack(context, 'Entry saved.');
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return PageContent(
      maxWidth: 1000,
      child: RefreshIndicator(
        onRefresh: controller.load,
        color: AppColors.accent,
        child: ListView(
          key: const ValueKey<String>('journal-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: wide
              ? EdgeInsets.all(AppLayout.pageGutter(context))
              : const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  kShellContentBottomPadding,
                ),
          children: children,
        ),
      ),
    );
  }
}

/// "All pets" plus one chip per pet, mirroring the appointments filter.
class _JournalPetFilterRow extends StatelessWidget {
  const _JournalPetFilterRow({required this.controller, this.vertical = false});

  final JournalController controller;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    if (controller.pets.length < 2 && !vertical) {
      return const SizedBox.shrink();
    }
    final chips = <Widget>[
      AppChip(
        key: const ValueKey<String>('journal-pet-filter-all'),
        label: 'All pets',
        selected: controller.petFilterId == null,
        onTap: () => controller.selectPet(null),
      ),
      for (final pet in controller.pets)
        AppChip(
          key: ValueKey<String>('journal-pet-filter-${pet.id}'),
          label: pet.name,
          selected: controller.petFilterId == pet.id,
          onTap: () => controller.selectPet(pet.id),
        ),
    ];
    if (vertical) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: chips,
      );
    }
    return Padding(
      padding: EdgeInsets.only(
        bottom: AppLayout.usesDesktopLayout(context) ? 0 : AppSpacing.md,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(spacing: AppSpacing.sm, children: chips),
      ),
    );
  }
}

/// 34 px tinted tile carrying the entry's kind icon.
class _JournalKindIcon extends StatelessWidget {
  const _JournalKindIcon({required this.kind});

  final JournalKind kind;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: statusBackground(AppColors.accent, AppColors.surface),
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Icon(_iconFor(kind), size: 18, color: AppColors.accent),
    );
  }

  static IconData _iconFor(JournalKind kind) {
    return switch (kind) {
      JournalKind.walk => Icons.directions_walk,
      JournalKind.fed => Icons.restaurant_outlined,
      JournalKind.meds => Icons.medication_outlined,
      JournalKind.grooming => Icons.content_cut,
      JournalKind.training => Icons.school_outlined,
      JournalKind.note => Icons.sticky_note_2_outlined,
      JournalKind.symptom => Icons.sick_outlined,
    };
  }
}
