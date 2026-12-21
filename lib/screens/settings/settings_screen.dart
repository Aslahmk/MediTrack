import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../widgets/disclaimer_banner.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editProfileDialog(
    BuildContext context,
    WidgetRef ref,
    String currentName,
  ) async {
    final controller = TextEditingController(text: currentName);
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Your name'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Name is required' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(appActionsProvider).saveProfile(controller.text.trim());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated.')),
        );
      }
    }
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset All Local Data?'),
        content: const Text(
          'This will permanently delete your profile, medicines, schedules, '
          'intake history, stock movements, and cancel all local reminders on '
          'this device. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.missed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset Everything'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(appActionsProvider).resetAllData();
      if (context.mounted) {
        context.go('/onboarding');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final profileAsync = ref.watch(profileProvider);
    final permAsync = ref.watch(notificationPermissionProvider);
    final dataAsync = ref.watch(appDataProvider);

    final profileName = profileAsync.valueOrNull?.name ?? 'User';
    final hasDemo =
        dataAsync.valueOrNull?.medicines.any((m) => m.isDemo) ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // Profile
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  Icons.person_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              title: Text(profileName),
              subtitle: const Text('Local profile (stored offline)'),
              trailing: TextButton(
                onPressed: () => _editProfileDialog(context, ref, profileName),
                child: const Text('Edit'),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Appearance
          _SettingsSection(
            title: 'Appearance',
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode_outlined, size: 18),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode_outlined, size: 18),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                      icon: Icon(Icons.brightness_auto_outlined, size: 18),
                    ),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (sel) => ref
                      .read(settingsProvider.notifier)
                      .setThemeMode(sel.first),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Notifications
          _SettingsSection(
            title: 'Notifications & Reminders',
            children: [
              permAsync.when(
                loading: () => const ListTile(
                  title: Text('Checking notification permissions...'),
                ),
                error: (e, _) => ListTile(
                  title: const Text('Permission check unavailable'),
                  subtitle: Text('$e'),
                ),
                data: (status) => Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        status.notificationsGranted
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_off_rounded,
                        color: status.notificationsGranted
                            ? AppColors.taken
                            : AppColors.missed,
                      ),
                      title: Text(
                        status.notificationsGranted
                            ? 'Notifications allowed'
                            : 'Notifications disabled',
                      ),
                      subtitle: Text(
                        'Exact alarms: ${status.exactAlarmGranted ? "Granted" : "Fallback (inexact)"} • TZ: ${status.timezoneName}',
                      ),
                      trailing: TextButton(
                        onPressed: () async {
                          await ref
                              .read(notificationServiceProvider)
                              .requestPermissions();
                          ref.invalidate(notificationPermissionProvider);
                          await ref
                              .read(appActionsProvider)
                              .syncNotifications();
                        },
                        child: const Text('Grant'),
                      ),
                    ),
                    if (!status.exactAlarmGranted)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: DisclaimerBanner(
                          icon: Icons.warning_amber_rounded,
                          text:
                              'Exact alarm permission is not enabled. MediTrack uses Android inexact fallback scheduling, which may delay reminders to save battery.',
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Enable scheduled reminders'),
                subtitle:
                    const Text('Schedule local reminders for active doses'),
                value: settings.notificationsEnabled,
                onChanged: (val) async {
                  await ref
                      .read(settingsProvider.notifier)
                      .setNotificationsEnabled(val);
                  await ref.read(appActionsProvider).syncNotifications();
                },
              ),
              SwitchListTile(
                title: const Text('Sound'),
                value: settings.soundEnabled,
                onChanged: (val) async {
                  await ref
                      .read(settingsProvider.notifier)
                      .setSoundEnabled(val);
                  await ref.read(appActionsProvider).syncNotifications();
                },
              ),
              SwitchListTile(
                title: const Text('Vibration'),
                value: settings.vibrationEnabled,
                onChanged: (val) async {
                  await ref
                      .read(settingsProvider.notifier)
                      .setVibrationEnabled(val);
                  await ref.read(appActionsProvider).syncNotifications();
                },
              ),
              ListTile(
                leading: const Icon(Icons.snooze_rounded),
                title: const Text('Snooze duration'),
                subtitle: Text('${settings.snoozeMinutes} minutes'),
                trailing: DropdownButton<int>(
                  value: settings.snoozeMinutes,
                  underline: const SizedBox.shrink(),
                  items: AppConstants.snoozeOptionsMinutes
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text('$m min'),
                        ),
                      )
                      .toList(),
                  onChanged: (val) async {
                    if (val == null) return;
                    await ref
                        .read(settingsProvider.notifier)
                        .setSnoozeMinutes(val);
                    await ref.read(appActionsProvider).syncNotifications();
                  },
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        await ref
                            .read(appActionsProvider)
                            .sendTestNotification();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Test notification sent. Check your notification shade.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.notifications_rounded),
                      label: const Text('Send Test Notification'),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppConstants.notificationLimitationNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Demo & Data
          _SettingsSection(
            title: 'Data & Demo',
            children: [
              ListTile(
                leading: const Icon(Icons.history_rounded),
                title: const Text('Medication History'),
                subtitle: const Text('Search and filter all recorded doses'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/history'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.science_outlined),
                title: Text(hasDemo ? 'Clear Demo Data' : 'Load Demo Data'),
                subtitle: Text(
                  hasDemo
                      ? 'Removes fictional sample records only'
                      : 'Add clearly marked sample medicines (reminders off)',
                ),
                onTap: () async {
                  if (hasDemo) {
                    await ref.read(appActionsProvider).clearDemoData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Demo records removed.')),
                      );
                    }
                  } else {
                    await ref.read(appActionsProvider).loadDemoData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Demo records loaded (reminders disabled).',
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.delete_forever_outlined,
                  color: AppColors.missed,
                ),
                title: const Text(
                  'Reset local data',
                  style: TextStyle(color: AppColors.missed),
                ),
                subtitle: const Text(
                  'Erase all records, profile, and settings on this device',
                ),
                onTap: () => _confirmReset(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // About & Privacy
          const _SettingsSection(
            title: 'About & Privacy',
            children: [
              ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text(AppConstants.appName),
                subtitle: Text(
                  'Version ${AppConstants.appVersion} • ${AppConstants.appTagline}',
                ),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.lock_outline_rounded),
                title: Text('Offline Privacy'),
                subtitle: Text(
                  'All data is stored locally in an SQLite database on this device. '
                  'No account, cloud sync, analytics SDK, or external backend is used.',
                ),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.timer_outlined),
                title: Text('Missed Dose Window'),
                subtitle: Text(AppConstants.missedWindowExplanation),
              ),
            ],
          ),
          const SizedBox(height: 14),

          const DisclaimerBanner(),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
          ),
        ),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}
