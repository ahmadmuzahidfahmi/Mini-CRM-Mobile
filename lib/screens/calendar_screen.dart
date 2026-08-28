import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/activity.dart';
import '../providers/activity_provider.dart';
import '../providers/auth_provider.dart';
import '../utils/ui_helpers.dart';
import '../widgets/app_drawer.dart';
import 'activity_create_screen.dart';
import 'activity_detail_screen.dart';

const _weekdayHeaders = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Month grid built by hand (Table/GridView, no calendar package) —
/// activities grouped by Dead_Line day. "Reschedule" happens by opening
/// an activity's edit form and changing the deadline (same PUT the web
/// app's dedicated reschedule endpoint would hit), since there's no
/// bespoke drag-to-reschedule endpoint in the API to call from here.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _focusedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ActivityProvider>();
      if (provider.allActivities.isEmpty) provider.fetchActivities();
    });
  }

  void _changeMonth(int delta) {
    setState(() => _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1));
  }

  Map<String, List<Activity>> _groupByDay(List<Activity> activities) {
    final grouped = <String, List<Activity>>{};
    for (final activity in activities) {
      final deadline = activity.deadline;
      if (deadline == null) continue;
      final key = '${deadline.year}-${deadline.month}-${deadline.day}';
      (grouped[key] ??= []).add(activity);
    }
    return grouped;
  }

  /// Opens the Log Activity form with the deadline pre-set to the tapped
  /// day (9:00 AM by default — the user can adjust it). Refreshes the
  /// month grid if something was actually created.
  Future<void> _addActivityFor(DateTime day) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ActivityCreateScreen(
          initialDeadline: DateTime(day.year, day.month, day.day, 9, 0),
        ),
      ),
    );
    if (created == true && mounted) {
      context.read<ActivityProvider>().fetchActivities();
    }
  }

  void _showDayActivities(DateTime day, List<Activity> activities) {
    final canWrite = context.read<AuthProvider>().currentUser?.canWrite ?? true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatDate(day), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  if (canWrite)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        _addActivityFor(day);
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add activity'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: activities.isEmpty
                  ? const Center(child: Text('No activities due this day.', style: TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      controller: scrollController,
                      itemCount: activities.length,
                      itemBuilder: (context, index) {
                        final activity = activities[index];
                        return ListTile(
                          leading: Icon(activityTypeIcon(activity.type), color: activityStatusColor(activity.status)),
                          title: Text(activity.subject),
                          subtitle: Text('${activity.status} · ${formatDateTime(activity.deadline)}'),
                          trailing: activity.isOverdue ? const Icon(Icons.warning_amber_rounded, color: Colors.red) : null,
                          onTap: () {
                            Navigator.of(context).pop();
                            Navigator.of(this.context).push(
                              MaterialPageRoute(builder: (_) => ActivityDetailScreen(activityId: activity.id)),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ActivityProvider>();

    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: const AppDrawer(currentRoute: 'calendar'),
      appBar: AppBar(
        title: const Text('Calendar'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
      ),
      body: provider.isLoading && provider.allActivities.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => context.read<ActivityProvider>().fetchActivities(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (provider.errorMessage != null) errorBanner(provider.errorMessage!),
                  _buildMonthHeader(),
                  const SizedBox(height: 12),
                  _buildGrid(_groupByDay(provider.allActivities)),
                ],
              ),
            ),
    );
  }

  Widget _buildMonthHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _changeMonth(-1)),
        Text(
          '${_monthNames[_focusedMonth.month - 1]} ${_focusedMonth.year}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _changeMonth(1)),
      ],
    );
  }

  Widget _buildGrid(Map<String, List<Activity>> grouped) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final leadingBlanks = firstOfMonth.weekday % 7; // Sunday-first grid
    final gridStart = firstOfMonth.subtract(Duration(days: leadingBlanks));
    final today = DateTime.now();

    return Column(
      children: [
        Row(
          children: _weekdayHeaders
              .map((day) => Expanded(
                    child: Center(child: Text(day, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold))),
                  ))
              .toList(),
        ),
        const SizedBox(height: 4),
        ...List.generate(6, (week) {
          return Row(
            children: List.generate(7, (weekday) {
              final day = gridStart.add(Duration(days: week * 7 + weekday));
              final inMonth = day.month == _focusedMonth.month;
              final isToday = day.year == today.year && day.month == today.month && day.day == today.day;
              final dayActivities = grouped['${day.year}-${day.month}-${day.day}'] ?? const <Activity>[];
              final hasOverdue = dayActivities.any((a) => a.isOverdue);

              return Expanded(
                child: GestureDetector(
                  onTap: () => _showDayActivities(day, dayActivities),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isToday ? kPrimaryColor.withValues(alpha: 0.12) : Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: isToday ? Border.all(color: kPrimaryColor) : null,
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${day.day}',
                          style: TextStyle(
                            fontSize: 13,
                            color: inMonth ? Colors.black87 : Colors.grey.shade400,
                            fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (dayActivities.isNotEmpty)
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasOverdue ? Colors.red : kPrimaryColor,
                            ),
                          )
                        else
                          const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
              );
            }),
          );
        }),
      ],
    );
  }
}
