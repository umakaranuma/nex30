import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../services/vision_photos.dart';
import '../../state/app_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final actions = ref.read(appProvider.notifier);
    final router = GoRouter.of(context);
    await actions.sync();
    if (!context.mounted) return;
    final unsynced = actions.pendingChanges;
    final photos = ref
        .read(appProvider)
        .visionCards
        .any((g) => g.visionImage!.startsWith(photoPrefix));
    final yes = await confirm(
      context,
      title: 'Sign out?',
      message: [
        unsynced > 0
            ? '$unsynced changes have not synced and will be lost.'
            : 'Your resolutions are removed from this phone and stay in your '
                  'account.',
        if (photos)
          'Your Vision Board photos are only on this phone, so they will be '
              'deleted.',
      ].join(' '),
      action: 'Sign out',
    );
    if (!yes) return;
    await actions.signOut();
    router.go('/today');
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref, {
    required bool account,
  }) async {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final yes = await confirm(
      context,
      title: account ? 'Delete your account?' : 'Erase everything?',
      message: account
          ? 'Your resolutions and history are erased permanently. This does not '
                'cancel a store subscription: cancel that in Google Play or the '
                'App Store.'
          : 'Your resolutions and history on this phone are erased permanently.',
      action: account ? 'Delete account' : 'Erase',
    );
    if (!yes) return;
    final actions = ref.read(appProvider.notifier);
    try {
      await (account ? actions.deleteAccount() : actions.eraseDevice());
      router.go('/today');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _overview(BuildContext context, WidgetRef ref, bool on) async {
    final actions = ref.read(appProvider.notifier);
    if (!on) return actions.setOverviewTime(null);
    final time = await pickTime(
      context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (time == null) return;
    final allowed = await ref.read(notificationProvider).requestPermission();
    if (!allowed) {
      if (context.mounted) {
        showMessage(context, 'Notifications are turned off for this app.');
      }
      return;
    }
    await actions.setOverviewTime(
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}',
    );
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    if (!ref.read(appProvider).signedIn) {
      showMessage(context, 'Log in to restore your purchase.');
      context.push('/login?next=paywall');
      return;
    }
    try {
      final ok = await ref.read(appProvider.notifier).restorePurchases();
      if (context.mounted) {
        showMessage(context, ok ? 'Pro restored.' : 'No subscription found.');
      }
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final c = context.colors;
    final actions = ref.read(appProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(Gap.m),
          children: [
            AppCard(
              padding: const EdgeInsets.all(Gap.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconTile(
                        data.signedIn
                            ? Icons.cloud_done_outlined
                            : Icons.phone_android,
                        color: data.signedIn ? c.primary : c.accent,
                      ),
                      const SizedBox(width: Gap.card),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.email ?? 'Saved on this phone only',
                              style: context.texts.titleSmall,
                            ),
                            Text(
                              data.signedIn
                                  ? 'Backed up to your account.'
                                  : data.isGuest
                                  ? 'Sign in to back up and sync your '
                                        'resolutions.'
                                  : 'Signed out. Sign in again to keep syncing.',
                              style: context.texts.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!data.signedIn) ...[
                    const SizedBox(height: Gap.card),
                    PrimaryButton(
                      label: 'Sign in',
                      onPressed: () => context.push('/login'),
                    ),
                  ],
                ],
              ),
            ),
            const SectionTitle('About you'),
            AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('About me'),
                subtitle: const Text('Change what you want to improve'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/welcome'),
              ),
            ),
            const SectionTitle('Plan'),
            GroupCard(
              children: [
                ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: Text(data.isPro ? 'Pro' : 'Upgrade to Pro'),
                  subtitle: Text(
                    'AI help: ${plural(data.aiRequestsLeft, 'request')} left'
                    '${data.isPro ? ' this month' : ' in your free trial'}',
                  ),
                  trailing: data.isPro ? null : const Icon(Icons.chevron_right),
                  onTap: data.isPro ? null : () => context.push('/paywall'),
                ),
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore purchases'),
                  onTap: () => _restore(context, ref),
                ),
                if (data.isPro && !Env.isDemo)
                  ListTile(
                    leading: const Icon(Icons.manage_accounts_outlined),
                    title: const Text('Manage subscription'),
                    onTap: () async {
                      final url = await ref
                          .read(billingProvider)
                          .managementUrl();
                      if (url != null) {
                        await launchUrl(
                          Uri.parse(url),
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                  ),
              ],
            ),
            const SectionTitle('Preferences'),
            GroupCard(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Daily overview'),
                  subtitle: Text(
                    data.overviewTime == null
                        ? 'One reminder for the whole day'
                        : 'Every day at ${data.overviewTime}',
                  ),
                  value: data.overviewTime != null,
                  onChanged: (on) => _overview(context, ref, on),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.local_fire_department_outlined),
                  title: const Text('Show streaks'),
                  subtitle: const Text('Days and weeks in a row on your cards'),
                  value: data.showStreaks,
                  onChanged: actions.setShowStreaks,
                ),
              ],
            ),
            const SizedBox(height: Gap.card),
            AppCard(
              padding: const EdgeInsets.all(Gap.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Appearance', style: context.texts.titleSmall),
                  const SizedBox(height: Gap.s),
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto),
                        label: Text('System'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {data.themeMode},
                    onSelectionChanged: (s) => actions.setThemeMode(s.first),
                  ),
                ],
              ),
            ),
            if (Env.privacyUrl.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                onTap: () => launchUrl(Uri.parse(Env.privacyUrl)),
              ),
            if (data.unsynced > 0) ...[
              const SizedBox(height: Gap.card),
              AppCard(
                borderColor: c.warning,
                child: Text(
                  '${data.unsynced} changes were refused by the server and are '
                  'only stored on this phone.',
                ),
              ),
            ],
            const SizedBox(height: Gap.l),
            if (data.signedIn) ...[
              OutlinedButton(
                onPressed: () => _signOut(context, ref),
                child: const Text('Sign out'),
              ),
              TextButton(
                onPressed: () => _delete(context, ref, account: true),
                child: Text(
                  'Delete account',
                  style: TextStyle(color: c.danger),
                ),
              ),
            ] else if (data.isGuest)
              TextButton(
                onPressed: () => _delete(context, ref, account: false),
                child: Text(
                  'Erase everything on this phone',
                  style: TextStyle(color: c.danger),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
