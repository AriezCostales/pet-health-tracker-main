/// Appointments destination: Upcoming/Past segmented control, a quiet pet
/// filter and one card per visit with a single status chip.
library;

import 'package:flutter/material.dart';

import '../../ui/kit/app_snack_bar.dart';

import '../../app/app_scope.dart';
import '../../app/navigation_requests.dart';
import '../../app/shell/app_shell.dart';
import '../../domain/models/appointment.dart';
import '../../domain/models/pet.dart';
import '../../ui/format/app_formats.dart';
import '../../ui/kit/app_card.dart';
import '../../ui/kit/app_chip.dart';
import '../../ui/kit/empty_state.dart';
import '../../ui/kit/primary_button.dart';
import '../../ui/layout/adaptive_layout.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/theme/status_style.dart';
import 'appointment_actions_sheet.dart';
import 'appointment_form_sheet.dart';
import '../../ui/kit/workspace_table.dart';
import 'appointments_controller.dart';

/// Appointments destination.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  AppointmentsController? _controller;
  bool _branchActive = false;
  bool _calendar = false;
  DateTime? _day;
  String _query = '';
  bool? _ascending;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload when the shell makes this branch active again: a visit booked
    // from the centre action shows up without a manual pull-to-refresh.
    final bool active = TickerMode.valuesOf(context).enabled;
    if (_controller == null) {
      final AppointmentsController controller = AppointmentsController(
        AppScope.of(context),
      );
      _controller = controller;
      NavigationRequests.householdRevision.addListener(_onHouseholdWrite);
      _branchActive = active;
      if (active) {
        controller.load();
        _applyRequestedFilter();
      }
      return;
    }
    if (active && !_branchActive) {
      _controller!.load();
    }
    _branchActive = active;
    if (active) {
      _applyRequestedFilter();
    }
  }

  /// A tap on Home's appointment card asks for one pet; take it and clear it.
  void _applyRequestedFilter() {
    final PetFilterRequest? pending =
        NavigationRequests.appointmentsFilter.value;
    if (pending == null) {
      return;
    }
    NavigationRequests.appointmentsFilter.value = null;
    // A null pet id means "this visit is the household's": show everything
    // rather than leaving whatever filter was applied last time.
    _controller?.selectPet(pending.petId);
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

  Future<void> _openActions(
    BuildContext context,
    Appointment appointment,
  ) async {
    final AppointmentActionResult? result = await showAppointmentActionsSheet(
      context,
      appointment: appointment,
      controller: _controller!,
    );
    if (result == null || !context.mounted) {
      return;
    }
    showAppSnack(context, result.message);
  }

  @override
  Widget build(BuildContext context) {
    final AppointmentsController controller = _controller!;
    final bool wide = AppLayout.usesDesktopLayout(context);
    final double gutter = wide ? AppLayout.pageGutter(context) : AppSpacing.xl;
    return Scaffold(
      appBar: wide && AppShellSelection.maybeOf(context) != null
          ? null
          : AppBar(title: const Text('Appointments')),
      body: SafeArea(
        child: PageContent(
          child: ListenableBuilder(
            listenable: controller,
            builder: (BuildContext context, Widget? child) => Column(
              crossAxisAlignment: wide
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.center,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    wide ? gutter : AppSpacing.sm,
                    gutter,
                    AppSpacing.md,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: wide ? 320 : double.infinity,
                            ),
                            child: SegmentedButton<AppointmentsTab>(
                              segments: const <ButtonSegment<AppointmentsTab>>[
                                ButtonSegment<AppointmentsTab>(
                                  value: AppointmentsTab.upcoming,
                                  label: Text(
                                    'Upcoming',
                                    key: ValueKey<String>(
                                      'appointments-tab-upcoming',
                                    ),
                                  ),
                                ),
                                ButtonSegment<AppointmentsTab>(
                                  value: AppointmentsTab.past,
                                  label: Text(
                                    'Past',
                                    key: ValueKey<String>(
                                      'appointments-tab-past',
                                    ),
                                  ),
                                ),
                              ],
                              selected: <AppointmentsTab>{controller.tab},
                              onSelectionChanged:
                                  (Set<AppointmentsTab> selection) {
                                    controller.selectTab(selection.first);
                                  },
                              showSelectedIcon: false,
                              expandedInsets: EdgeInsets.zero,
                              style: const ButtonStyle(
                                minimumSize: WidgetStatePropertyAll<Size>(
                                  Size(0, 44),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (wide && MediaQuery.sizeOf(context).width >= 1000)
                        TextButton.icon(
                          onPressed: () async {
                            final saved = await showAppointmentBookingSheet(
                              context,
                              services: AppScope.of(context),
                              initialPetId: controller.petFilterId,
                            );
                            if (saved == true && mounted) {
                              NavigationRequests.bumpHousehold();
                            }
                          },
                          icon: const Icon(Icons.add),
                          label: const Text('Book visit'),
                        ),
                      if (wide)
                        IconButton(
                          onPressed: controller.refresh,
                          tooltip: 'Refresh appointments',
                          icon: const Icon(Icons.refresh),
                        ),
                    ],
                  ),
                ),
                if (controller.pets.isNotEmpty)
                  _PetFilterRow(controller: controller),
                if (wide && MediaQuery.sizeOf(context).width >= 1000)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      0,
                      gutter,
                      AppSpacing.md,
                    ),
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 220,
                          child: TextFormField(
                            initialValue: _query,
                            onChanged: (value) =>
                                setState(() => _query = value),
                            decoration: const InputDecoration(
                              labelText: 'Search visits',
                              isDense: true,
                              prefixIcon: Icon(Icons.search),
                            ),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Table'),
                          selected: !_calendar,
                          onSelected: (_) => setState(() => _calendar = false),
                        ),
                        ChoiceChip(
                          label: const Text('Calendar'),
                          selected: _calendar,
                          onSelected: (_) => setState(() => _calendar = true),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _AppointmentsBody(
                    calendarDay:
                        wide &&
                            _calendar &&
                            MediaQuery.sizeOf(context).width >= 1000
                        ? (_day ??
                              (controller
                                          .appointments
                                          .firstOrNull
                                          ?.scheduledAt ??
                                      AppScope.of(context).now())
                                  .toLocal())
                        : null,
                    onSelectDay: (day) => setState(() => _day = day),
                    query: wide && MediaQuery.sizeOf(context).width >= 1000
                        ? _query
                        : '',
                    ascending:
                        _ascending ??
                        controller.tab == AppointmentsTab.upcoming,
                    onSort: (_, value) => setState(() => _ascending = value),
                    controller: controller,
                    onOpen: (Appointment appointment) =>
                        _openActions(context, appointment),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal "All pets" + one chip per pet. Quiet: chips, not a second bar.
class _PetFilterRow extends StatelessWidget {
  const _PetFilterRow({required this.controller});

  final AppointmentsController controller;

  @override
  Widget build(BuildContext context) {
    final double gutter = AppLayout.usesDesktopLayout(context)
        ? AppLayout.pageGutter(context)
        : AppSpacing.xl;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, AppSpacing.md),
      child: Row(
        children: <Widget>[
          AppChip(
            key: const ValueKey<String>('appointment-pet-filter-all'),
            label: 'All pets',
            selected: controller.petFilterId == null,
            onTap: () => controller.selectPet(null),
          ),
          for (final Pet pet in controller.pets)
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              child: AppChip(
                key: ValueKey<String>('appointment-pet-filter-${pet.id}'),
                label: pet.name,
                selected: controller.petFilterId == pet.id,
                onTap: () => controller.selectPet(pet.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _AppointmentsBody extends StatelessWidget {
  const _AppointmentsBody({
    required this.controller,
    required this.onOpen,
    required this.calendarDay,
    required this.onSelectDay,
    required this.query,
    required this.ascending,
    required this.onSort,
  });
  final String query;
  final bool ascending;
  final DataColumnSortCallback onSort;
  final DateTime? calendarDay;
  final ValueChanged<DateTime> onSelectDay;

  final AppointmentsController controller;
  final ValueChanged<Appointment> onOpen;

  @override
  Widget build(BuildContext context) {
    if (controller.isLoading && controller.appointments.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.accent),
      );
    }
    final String? error = controller.loadError;
    if (error != null && controller.appointments.isEmpty) {
      return EmptyState(
        key: const ValueKey<String>('appointments-error'),
        icon: Icons.cloud_off_outlined,
        title: 'Could not load appointments',
        message: error,
        action: SecondaryButton(label: 'Try again', onPressed: controller.load),
      );
    }
    if (controller.appointments.isEmpty && calendarDay == null) {
      final bool upcoming = controller.tab == AppointmentsTab.upcoming;
      return EmptyState(
        key: const ValueKey<String>('appointments-empty'),
        icon: upcoming ? Icons.event_available_outlined : Icons.history,
        title: upcoming ? 'No upcoming visits' : 'No past visits',
        message: upcoming
            ? 'Booked vet visits show up here.'
            : 'Completed and closed visits land here.',
      );
    }
    final bool wide = AppLayout.usesDesktopLayout(context);
    final term = query.trim().toLowerCase();
    final shown = controller.appointments
        .where(
          (visit) =>
              '${visit.clinicName} ${visit.purpose} ${visit.status.label} ${controller.petLabelFor(visit.petId)}'
                  .toLowerCase()
                  .contains(term),
        )
        .toList();
    Widget cardAt(int index) {
      final Appointment appointment = shown[index];
      return _AppointmentCard(
        key: ValueKey<String>('appointment-card-${appointment.id}'),
        appointment: appointment,
        petLabel: controller.petLabelFor(appointment.petId),
        onTap: () => onOpen(appointment),
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double gutter = wide
            ? AppLayout.pageGutter(context)
            : AppSpacing.xl;
        final double available = constraints.maxWidth - gutter * 2;
        if (wide && available >= 720) {
          final day = calendarDay;
          final visits =
              controller.appointments
                  .where(
                    (visit) =>
                        day == null ||
                        DateUtils.isSameDay(day, visit.scheduledAt.toLocal()),
                  )
                  .toList()
                ..sort(
                  (a, b) => ascending
                      ? a.scheduledAt.compareTo(b.scheduledAt)
                      : b.scheduledAt.compareTo(a.scheduledAt),
                );
          final table = WorkspaceTable(
            sortColumnIndex: 0,
            sortAscending: ascending,
            columns: [
              DataColumn(label: const Text('When'), onSort: onSort),
              DataColumn(label: Text('Pet')),
              DataColumn(label: Text('Clinic')),
              DataColumn(label: Text('Purpose')),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('Actions')),
            ],
            rows: [
              for (final visit in visits)
                DataRow(
                  cells: [
                    DataCell(Text(formatDateTimeLabel(visit.scheduledAt))),
                    DataCell(Text(controller.petLabelFor(visit.petId))),
                    DataCell(
                      SizedBox(
                        width: 150,
                        child: Text(
                          visit.clinicName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(
                      SizedBox(
                        width: 120,
                        child: Text(
                          visit.purpose,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(
                      WorkspaceStatus(
                        visit.status.label,
                        foreground: appointmentStatusPalette(visit.status)
                            .foreground,
                        background: appointmentStatusPalette(visit.status)
                            .background,
                      ),
                    ),
                    DataCell(
                      TextButton(
                        onPressed: () => onOpen(visit),
                        child: const Text('Manage'),
                      ),
                    ),
                  ],
                ),
            ],
          );
          return ListView(
            key: const ValueKey<String>('appointments-list'),
            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, gutter),
            children: [
              if (day != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 350,
                    child: CalendarDatePicker(
                      initialDate: day,
                      firstDate: DateTime(day.year - 100),
                      lastDate: DateTime(day.year + 100),
                      onDateChanged: onSelectDay,
                    ),
                  ),
                ),
              if (visits.isEmpty)
                Text(
                  day == null
                      ? 'No matching visits.'
                      : 'No visits on this date.',
                )
              else
                table,
            ],
          );
        }
        final int count = shown.length;
        if (count == 0) return const Center(child: Text('No matching visits.'));
        return RefreshIndicator(
          onRefresh: controller.refresh,
          color: AppColors.accent,
          child: ListView.separated(
            key: const ValueKey<String>('appointments-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              gutter,
              0,
              gutter,
              wide ? gutter : kShellContentBottomPadding,
            ),
            itemCount: count,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) => cardAt(index),
          ),
        );
      },
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    super.key,
    required this.appointment,
    required this.petLabel,
    required this.onTap,
  });

  final Appointment appointment;
  final String petLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DateTime local = appointment.scheduledAt.toLocal();
    return AppCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          _DateBlock(appointment: appointment),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  petLabel,
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  appointment.clinicName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  // A non-breaking space keeps "· 9:30 AM" together, so the
                  // separator never dangles at the end of a wrapped line.
                  '${appointment.purpose} ·\u00A0${formatTimeOfDay(local)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppChip.appointment(appointment.status),
        ],
      ),
    );
  }
}

/// Tinted weekday + day block; its colours come from the status palette.
class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final DateTime local = appointment.scheduledAt.toLocal();
    final StatusPalette palette = appointmentStatusPalette(appointment.status);
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: AppRadii.chipRadius,
      ),
      child: Column(
        children: <Widget>[
          Text(
            formatWeekdayShort(local).toUpperCase(),
            style: AppTextStyles.caption.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            formatDayOfMonth(local),
            style: Theme.of(context).textTheme.titleLarge!
                .copyWith(color: palette.foreground),
          ),
        ],
      ),
    );
  }
}
