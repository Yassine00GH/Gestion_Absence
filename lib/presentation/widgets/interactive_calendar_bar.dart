import 'package:flutter/material.dart';

/// Interactive calendar bar providing Day & Week view toggles and day selection.
class InteractiveCalendarBar extends StatelessWidget {
  final DateTime selectedDate;
  final bool isWeekView;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<bool> onViewModeChanged;

  static const List<String> _frenchMonths = [
    'Janvier',
    'Février',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Août',
    'Septembre',
    'Octobre',
    'Novembre',
    'Décembre',
  ];

  static const List<String> _frenchMonthsShort = [
    'Janv.',
    'Févr.',
    'Mars',
    'Avr.',
    'Mai',
    'Juin',
    'Juil.',
    'Août',
    'Sept.',
    'Oct.',
    'Nov.',
    'Déc.',
  ];

  static const List<String> _frenchDays = [
    'LUN',
    'MAR',
    'MER',
    'JEU',
    'VEN',
    'SAM',
    'DIM',
  ];

  const InteractiveCalendarBar({
    super.key,
    required this.selectedDate,
    required this.isWeekView,
    required this.onDateSelected,
    required this.onViewModeChanged,
  });

  /// Check whether two dates represent the same calendar day (local time, never UTC).
  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Returns the Monday of the week containing [date] in local calendar time.
  DateTime _getMonday(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final monday = _getMonday(selectedDate);
    // 7 days in a full week (Monday through Sunday)
    final weekDays = List.generate(
      7,
      (i) => DateTime(monday.year, monday.month, monday.day + i),
    );
    final now = DateTime.now();
    final isTodaySelected = isSameDay(selectedDate, now);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: Navigation, "Aujourd'hui" & View Mode Toggle (responsive, zero-overflow)
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 370;
              final monthName = isNarrow
                  ? _frenchMonthsShort[selectedDate.month - 1]
                  : _frenchMonths[selectedDate.month - 1];
              final monthLabel = '$monthName ${selectedDate.year}'.toUpperCase();
              final todayText = isNarrow ? 'Auj.' : 'Aujourd\'hui';

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: constraints.maxWidth > 16
                          ? constraints.maxWidth - 16
                          : 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Left: Month Navigation with Chevrons
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: const Icon(Icons.chevron_left, size: 20),
                              tooltip: 'Semaine précédente',
                              onPressed: () => onDateSelected(
                                DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day - 7,
                                ),
                              ),
                            ),
                            Text(
                              monthLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                letterSpacing: 0.2,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: const Icon(Icons.chevron_right, size: 20),
                              tooltip: 'Semaine suivante',
                              onPressed: () => onDateSelected(
                                DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day + 7,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(width: 4),

                        // Center: "Aujourd'hui" button (always visible; disabled/greyed out when on today)
                        Tooltip(
                          message: isTodaySelected
                              ? 'Vous êtes déjà sur aujourd\'hui'
                              : 'Revenir à aujourd\'hui',
                          child: InkWell(
                            key: const Key('calendar_today_button'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: isTodaySelected
                                ? null
                                : () => onDateSelected(
                                      DateTime(now.year, now.month, now.day),
                                    ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isTodaySelected
                                    ? Colors.grey.shade100
                                    : primaryColor.withAlpha(20),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isTodaySelected
                                      ? Colors.grey.shade300
                                      : primaryColor.withAlpha(50),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.today,
                                    size: 14,
                                    color: isTodaySelected
                                        ? Colors.grey.shade400
                                        : primaryColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    todayText,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isTodaySelected
                                          ? Colors.grey.shade400
                                          : primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 6),

                        // Right: View Mode Toggle (Jour / Semaine)
                        // Compact custom pill toggle without bloated Material 3 checkmarks or margins
                        Container(
                          key: const Key('calendar_view_mode_toggle'),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          padding: const EdgeInsets.all(2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ViewModeTab(
                                key: const Key('calendar_view_day_tab'),
                                label: 'Jour',
                                isSelected: !isWeekView,
                                primaryColor: primaryColor,
                                onTap: () => onViewModeChanged(false),
                              ),
                              _ViewModeTab(
                                key: const Key('calendar_view_week_tab'),
                                label: 'Semaine',
                                isSelected: isWeekView,
                                primaryColor: primaryColor,
                                onTap: () => onViewModeChanged(true),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),

          // Days Row (Mon - Sun, all 7 days)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: weekDays.map((day) {
                final isSelected = !isWeekView && isSameDay(day, selectedDate);
                final isToday = isSameDay(day, now);
                final dayLabel = _frenchDays[day.weekday - 1];

                // Border logic:
                // - isToday && isSelected: distinct Amber border
                // - isToday && !isSelected: distinct Primary border
                // - !isToday && isSelected: Primary border
                // - !isToday && !isSelected: light grey border
                final Border border;
                if (isToday && isSelected) {
                  border = Border.all(color: Colors.amber.shade400, width: 2.0);
                } else if (isToday && !isSelected) {
                  border = Border.all(color: primaryColor, width: 1.5);
                } else if (isSelected) {
                  border = Border.all(color: primaryColor, width: 1.5);
                } else {
                  border = Border.all(color: Colors.grey.shade300, width: 1.0);
                }

                // Background color logic:
                // - isSelected: filled with primary color
                // - isToday && !isSelected: subtle tinted background
                // - default: light grey
                final Color backgroundColor;
                if (isSelected) {
                  backgroundColor = primaryColor;
                } else if (isToday) {
                  backgroundColor = primaryColor.withAlpha(15);
                } else {
                  backgroundColor = Colors.grey.shade50;
                }

                // Text colors:
                final Color labelColor;
                final Color numberColor;
                if (isSelected) {
                  labelColor = Colors.white.withAlpha(220);
                  numberColor = Colors.white;
                } else if (isToday) {
                  labelColor = primaryColor;
                  numberColor = primaryColor;
                } else {
                  labelColor = Colors.grey.shade600;
                  numberColor = Colors.black87;
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3.0),
                  child: InkWell(
                    key: Key('calendar_day_${day.year}_${day.month}_${day.day}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      onDateSelected(day);
                      if (isWeekView) {
                        onViewModeChanged(false); // Switch to day view when tapping a day
                      }
                    },
                    child: Container(
                      width: 48,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: backgroundColor,
                        borderRadius: BorderRadius.circular(12),
                        border: border,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dayLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  isToday ? FontWeight.bold : FontWeight.w600,
                              color: labelColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${day.day}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: numberColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          // Repère visuel exclusif pour le jour actuel (Aujourd'hui) :
                          // Ce point indique uniquement la date du jour (jamais les séances).
                          if (isToday)
                            Container(
                              key: const Key('calendar_today_indicator_dot'),
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? Colors.amber.shade300
                                    : primaryColor,
                              ),
                            )
                          else
                            const SizedBox(height: 6),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewModeTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color primaryColor;
  final VoidCallback onTap;

  const _ViewModeTab({
    super.key,
    required this.label,
    required this.isSelected,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withAlpha(20),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? primaryColor : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }
}
