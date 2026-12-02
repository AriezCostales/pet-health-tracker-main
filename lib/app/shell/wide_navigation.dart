import 'package:flutter/material.dart';

import '../../ui/theme/app_theme.dart';
import 'shell_destinations.dart';

class WideNavigation extends StatelessWidget {
  const WideNavigation({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    this.ownerName,
    this.vaccinationAlerts = 0,
  });

  static const double compactWidth = 72;
  static const double expandedWidth = 232;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final String? ownerName;
  final int vaccinationAlerts;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < compactWidth) {
          return const SizedBox.shrink();
        }
        // Match the actual animated width to keep labels from overflowing
        // while the sidebar is moving.
        final bool extended = constraints.maxWidth >= expandedWidth - 24;
        return Material(
          color: AppColors.paper,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(right: BorderSide(color: AppColors.hairline)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppSpacing.md * 2).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                          child: Row(
                            mainAxisAlignment: extended
                                ? MainAxisAlignment.start
                                : MainAxisAlignment.center,
                            children: <Widget>[
                              ClipRRect(
                                borderRadius: AppRadii.controlRadius,
                                child: Image.asset(
                                  'assets/brand/petlog_logo.png',
                                  width: 40,
                                  height: 40,
                                  semanticLabel: 'PetLog',
                                ),
                              ),
                              if (extended) ...<Widget>[
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: ExcludeSemantics(
                                    child: Text(
                                      'PetLog',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        for (final int index in const [0, 4, 2, 5, 6, 1])
                          _destination(index, extended),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: AppSpacing.lg),
                        const Divider(),
                        const SizedBox(height: AppSpacing.sm),
                        _destination(3, extended),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _destination(int index, bool extended) {
    final ShellDestination destination = workspaceDestinations[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: _Destination(
        key: destination.key,
        icon: index == 0 ? Icons.dashboard_outlined : destination.icon,
        label: index == 0 ? 'Dashboard' : destination.label,
        extended: extended,
        selected: index == currentIndex,
        shortcut: 'Alt+${index + 1}',
        onTap: () => onSelect(index),
        detail: index == 3 ? ownerName : null,
        badge: index == 5 ? vaccinationAlerts : 0,
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({
    super.key,
    required this.icon,
    required this.label,
    required this.extended,
    required this.selected,
    required this.shortcut,
    required this.detail,
    required this.badge,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool extended;
  final bool selected;
  final String shortcut;
  final String? detail;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color foreground = selected ? AppColors.accent : AppColors.secondary;
    final BorderRadius radius = AppRadii.controlRadius;
    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '$label, $badge pets need attention' : label,
      child: Tooltip(
        message: '$label ($shortcut)',
        excludeFromSemantics: true,
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? AppColors.accentSurface : Colors.transparent,
            borderRadius: radius,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            focusColor: AppColors.focus.withValues(alpha: 0.19),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                mainAxisAlignment: extended
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: <Widget>[
                  if (extended) const SizedBox(width: AppSpacing.md),
                  Badge(
                    isLabelVisible: badge > 0 && !extended,
                    label: Text('$badge'),
                    child: Icon(icon, color: foreground, size: 22),
                  ),
                  if (extended) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (detail case final name?)
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption,
                              ),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.body.copyWith(
                                color: foreground,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (badge > 0) ...[
                      Badge(label: Text('$badge')),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WorkspaceBar extends StatelessWidget {
  const WorkspaceBar({
    super.key,
    required this.title,
    required this.onQuickActions,
    this.onSearch,
    this.onToggleNavigation,
    this.onOpenDrawer,
    this.onOpenDashboard,
    this.extended = false,
  });

  final String title;
  final VoidCallback onQuickActions;
  final VoidCallback? onSearch;
  final VoidCallback? onToggleNavigation;
  final VoidCallback? onOpenDrawer;
  final VoidCallback? onOpenDashboard;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.paper,
        border: Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              if (onOpenDrawer != null) ...<Widget>[
                IconButton(
                  key: const ValueKey<String>('open-desktop-navigation'),
                  tooltip: 'Open navigation',
                  onPressed: onOpenDrawer,
                  icon: const Icon(Icons.menu),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              if (onToggleNavigation != null) ...<Widget>[
                IconButton(
                  key: const ValueKey<String>('toggle-sidebar'),
                  tooltip: extended ? 'Collapse sidebar' : 'Expand sidebar',
                  onPressed: onToggleNavigation,
                  icon: const Icon(Icons.view_sidebar_outlined),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Semantics(
                  container: true,
                  headingLevel: 1,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (onOpenDashboard != null)
                IconButton(
                  key: const ValueKey<String>('open-dashboard'),
                  tooltip: 'Dashboard',
                  onPressed: onOpenDashboard,
                  icon: const Icon(Icons.dashboard_outlined),
                ),
              if (onSearch != null)
                IconButton(
                  onPressed: onSearch,
                  tooltip: 'Search',
                  icon: const Icon(Icons.search),
                ),
              if (onOpenDrawer != null)
                IconButton.filled(
                  key: const ValueKey<String>('centre-action'),
                  tooltip: 'Quick actions',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.accentSurface,
                    foregroundColor: AppColors.accent,
                  ),
                  onPressed: onQuickActions,
                  icon: const Icon(Icons.add, size: 20),
                )
              else
                Tooltip(
                  message: 'Quick actions (Ctrl+N)',
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accentSurface,
                      foregroundColor: AppColors.accent,
                      iconColor: AppColors.accent,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.controlRadius,
                      ),
                    ),
                    key: const ValueKey<String>('centre-action'),
                    onPressed: onQuickActions,
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text('Quick actions'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
