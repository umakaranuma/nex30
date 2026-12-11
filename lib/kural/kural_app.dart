import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import 'account_sheet.dart';
import 'books_screen.dart';
import 'collections_screen.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'plan_card.dart';
import 'pro_sheet.dart';
import 'quote.dart';
import 'quote_actions.dart';
import 'saved_screen.dart';
import 'sheets.dart';
import 'widget_studio.dart';

class KuralApp extends StatefulWidget {
  const KuralApp({super.key, this.controller});

  /// Tests supply their own; the app builds one from the configuration.
  final KuralController? controller;

  @override
  State<KuralApp> createState() => _KuralAppState();
}

class _KuralAppState extends State<KuralApp> with WidgetsBindingObserver {
  late final KuralController controller;
  int tab = 0;
  bool failed = false;

  Future<void> _start() async {
    if (failed) setState(() => failed = false);
    try {
      await controller.initialize();
    } catch (error, stack) {
      debugPrint('Startup failed: $error\n$stack');
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void initState() {
    super.initState();
    controller =
        widget.controller ??
        KuralController(
          client: Env.hasSupabase ? Supabase.instance.client : null,
        );
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  /// A mood or "Next" may have been tapped on the widget or lock screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && controller.ready) {
      controller.adoptNativeChoices();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => MaterialApp(
      title: 'Nex30',
      debugShowCheckedModeBanner: false,
      theme: kuralTheme(KuralColors.light),
      darkTheme: kuralTheme(),
      themeMode: controller.themeMode,
      // Keeps the phone's own bars readable and matching on every screen.
      builder: (context, child) {
        final colors = context.colors;
        final icons = colors.brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icons,
            statusBarBrightness: colors.brightness,
            systemNavigationBarColor: colors.background,
            systemNavigationBarIconBrightness: icons,
          ),
          child: child!,
        );
      },
      home: !controller.ready
          ? Scaffold(
              body: Center(
                child: failed
                    ? _StartFailed(retry: _start)
                    : const CircularProgressIndicator(),
              ),
            )
          : Scaffold(
              body: SafeArea(
                child: IndexedStack(
                  index: tab,
                  children: [
                    _Home(
                      controller: controller,
                      showBrowse: () => setState(() => tab = 1),
                      showProfile: () => setState(() => tab = 3),
                    ),
                    _Browse(controller: controller),
                    WidgetStudio(controller: controller),
                    _Profile(controller: controller),
                  ],
                ),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (index) => setState(() => tab = index),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.grid_view_outlined),
                    selectedIcon: Icon(Icons.grid_view_rounded),
                    label: 'Explore',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.widgets_outlined),
                    selectedIcon: Icon(Icons.widgets_rounded),
                    label: 'Widgets',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({
    required this.controller,
    required this.showBrowse,
    required this.showProfile,
  });
  final KuralController controller;
  final VoidCallback showBrowse;
  final VoidCallback showProfile;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    // The same mood as on the widget and lock screen.
    final mood = c.isPro ? c.settings.mood : 'daily';
    final current = c.quoteFor(mood) ?? c.allVisible.first;
    final trending = c
        .browse(mood: mood)
        .where((q) => q.id != current.id)
        .take(8)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nex30',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Words for the moment you are in',
                    style: TextStyle(color: context.colors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Profile',
              onPressed: widget.showProfile,
              icon: CircleAvatar(
                backgroundColor: context.colors.raised,
                child: Icon(
                  Icons.person_outline_rounded,
                  color: context.colors.accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'How are you feeling?',
          style: TextStyle(
            fontSize: 13,
            color: context.colors.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final value in moods) ...[
                ChoiceChip(
                  avatar: Text(moodEmoji(value)),
                  label: value == 'daily' || c.isPro
                      ? Text(moodLabel(value))
                      : Row(
                          children: [
                            Text(moodLabel(value)),
                            const SizedBox(width: 4),
                            const Icon(Icons.lock_outline_rounded, size: 13),
                          ],
                        ),
                  // A tick would sit on top of the emoji.
                  showCheckmark: false,
                  selected: value == mood,
                  onSelected: (_) {
                    if (value != 'daily' && !c.isPro) {
                      showPro(context, c);
                      return;
                    }
                    if (c.isPro) {
                      c.updateSettings(c.settings.copyWith(mood: value));
                    }
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(child: SectionTitle('Today’s thought')),
            Text(
              DateFormat('d MMM').format(DateTime.now()),
              style: TextStyle(color: context.colors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        QuoteTile(quote: current, controller: c, featured: true),
        NextThought(controller: c),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(child: SectionTitle('Keep reading')),
            TextButton(
              onPressed: widget.showBrowse,
              child: const Text('See all'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final quote in trending) ...[
          QuoteTile(quote: quote, controller: c),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _Browse extends StatefulWidget {
  const _Browse({required this.controller});
  final KuralController controller;
  @override
  State<_Browse> createState() => _BrowseState();
}

class _BrowseState extends State<_Browse> {
  String query = '';
  String? category;
  bool favorites = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final list = c.browse(
      query: query,
      category: category,
      favoritesOnly: favorites,
    );
    final locked = favorites
        ? 0
        : c.lockedMatches(query: query, category: category);
    final free = c.isPro
        ? c.allVisible.length
        : c.allVisible.length - c.lockedMatches();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: SectionTitle('Explore words')),
                  TextButton.icon(
                    onPressed: () => openBooks(context, c),
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text('Books'),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                c.isPro
                    ? '$free thoughts to discover'
                    : '$free free to read · '
                          '${c.allVisible.length - free} more with Pro',
                style: TextStyle(color: context.colors.muted),
              ),
              const SizedBox(height: 18),
              TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search number, Tamil or English',
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: category == null && !favorites,
                      onSelected: (_) => setState(() {
                        category = null;
                        favorites = false;
                      }),
                    ),
                    const SizedBox(width: 8),
                    for (final value in categories) ...[
                      ChoiceChip(
                        label: Text(
                          value[0].toUpperCase() + value.substring(1),
                        ),
                        selected: category == value && !favorites,
                        onSelected: (_) => setState(() {
                          category = value;
                          favorites = false;
                        }),
                      ),
                      const SizedBox(width: 8),
                    ],
                    ChoiceChip(
                      avatar: const Icon(
                        Icons.favorite_border_rounded,
                        size: 16,
                      ),
                      label: const Text('Saved'),
                      selected: favorites,
                      onSelected: (_) => setState(() {
                        favorites = true;
                        category = null;
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty && locked == 0
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Text(
                      'No words found. Try another search or category.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.colors.muted),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  itemCount: list.length + (locked > 0 ? 1 : 0),
                  itemBuilder: (context, i) => i < list.length
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: QuoteTile(quote: list[i], controller: c),
                        )
                      : LockedMore(
                          controller: c,
                          text: query.trim().isEmpty
                              ? '$locked more are part of Nex30 Pro'
                              : locked == 1
                              ? '1 more match is part of Nex30 Pro'
                              : '$locked more matches are part of Nex30 Pro',
                        ),
                ),
        ),
      ],
    );
  }
}

class _Profile extends StatelessWidget {
  const _Profile({required this.controller});
  final KuralController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        const SectionTitle('Your space'),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.colors.surface,
            border: Border.all(color: context.colors.line),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: context.colors.accentSoft,
                child: Icon(Icons.person_rounded, color: context.colors.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.signedIn
                          ? (c.fullName?.isNotEmpty == true
                                ? c.fullName!
                                : 'Your account')
                          : 'Welcome to Nex30',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      c.signedIn
                          ? (c.email ?? '')
                          : 'Read freely. Save what stays with you.',
                      style: TextStyle(
                        color: context.colors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (!c.signedIn)
          FilledButton(
            style: primaryButtonStyle(),
            onPressed: () => showAccountSheet(context, c),
            child: const Text('Create account or sign in'),
          ),
        if (c.isPro)
          const _Row(
            icon: Icons.auto_awesome_rounded,
            title: 'Nex30 Pro is active',
          ),
        const SizedBox(height: 25),
        const SectionTitle('Your library'),
        _Row(
          icon: Icons.favorite_border_rounded,
          title: 'Saved thoughts',
          subtitle:
              '${c.favoriteIds.length} saved '
              '${c.signedIn ? 'to your account' : 'on this phone'}',
          onTap: () => _push(context, SavedScreen(controller: c)),
        ),
        _Row(
          icon: Icons.collections_bookmark_outlined,
          title: 'Collections',
          subtitle: c.isPro
              ? c.collections.length == 1
                    ? '1 collection'
                    : '${c.collections.length} collections'
              : 'Part of Nex30 Pro',
          onTap: () => _push(context, CollectionsScreen(controller: c)),
        ),
        _Row(
          icon: Icons.menu_book_rounded,
          title: 'Books',
          subtitle: 'Thirukkural, Avvaiyar, Bharathiyar and more',
          onTap: () => openBooks(context, c),
        ),
        const SizedBox(height: 18),
        const SectionTitle('Appearance'),
        const SizedBox(height: 12),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto_outlined),
              label: Text('Phone'),
            ),
            ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode_outlined),
              label: Text('Light'),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode_outlined),
              label: Text('Dark'),
            ),
          ],
          selected: {c.themeMode},
          showSelectedIcon: false,
          onSelectionChanged: (choice) => c.setThemeMode(choice.first),
        ),
        const SizedBox(height: 6),
        Text(
          'Phone follows your phone’s own light or dark setting.',
          style: TextStyle(color: context.colors.muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        if (!c.isPro) ...[
          const SizedBox(height: 14),
          PlanCard(controller: c),
          const SizedBox(height: 14),
        ],
        Divider(color: context.colors.line),
        if (c.signedIn) ...[
          _Row(
            icon: Icons.restore_rounded,
            title: 'Restore purchases',
            onTap: () => _restore(context, c),
          ),
          if (c.billingAvailable)
            _Row(
              icon: Icons.credit_card_outlined,
              title: 'Manage subscription',
              onTap: () => _manageSubscription(context, c),
            ),
          _Row(
            icon: Icons.logout_rounded,
            title: 'Sign out',
            onTap: () => _signOut(context, c),
          ),
          _Row(
            icon: Icons.delete_outline_rounded,
            title: 'Delete account',
            onTap: () => _deleteAccount(context, c),
          ),
          Divider(color: context.colors.line),
        ],
        if (Env.privacyUrl.isNotEmpty)
          _Row(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy policy',
            onTap: () => openLink(Env.privacyUrl),
          ),
        if (Env.termsUrl.isNotEmpty)
          _Row(
            icon: Icons.description_outlined,
            title: 'Terms of use',
            onTap: () => openLink(Env.termsUrl),
          ),
        _Row(
          icon: Icons.info_outline_rounded,
          title: 'Sources and licenses',
          onTap: () => showLicensePage(
            context: context,
            applicationName: AppConfig.appName,
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    onTap: onTap,
  );
}

void _push(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

Future<void> _restore(BuildContext context, KuralController c) async {
  try {
    final restored = await c.restorePurchases();
    if (context.mounted) {
      toast(
        context,
        restored ? 'Nex30 Pro restored' : 'No active subscription found',
      );
    }
  } catch (error) {
    if (context.mounted) await showError(context, error);
  }
}

Future<void> _manageSubscription(
  BuildContext context,
  KuralController c,
) async {
  try {
    final url = await c.subscriptionManagementUrl();
    if (url != null) {
      await openLink(url);
    } else if (context.mounted) {
      await showInfo(
        context,
        'No active subscription',
        'Your store has no subscription management link for this account.',
      );
    }
  } catch (error) {
    if (context.mounted) await showError(context, error);
  }
}

Future<void> _signOut(BuildContext context, KuralController c) async {
  final sure = await confirm(
    context,
    title: 'Sign out?',
    body:
        'Saved thoughts and collections stay in your account and come back '
        'when you sign in again.',
    action: 'Sign out',
    cancel: 'Stay signed in',
  );
  if (!sure) return;
  try {
    await c.signOut();
  } catch (error) {
    if (context.mounted) await showError(context, error);
  }
}

Future<void> _deleteAccount(BuildContext context, KuralController c) async {
  final sure = await confirm(
    context,
    title: 'Delete your account?',
    body:
        'Your Nex30 account and synced data will be permanently removed. This '
        'cannot be undone. If you have a store subscription, cancel it '
        'separately in Manage subscription first; deleting this account does '
        'not cancel store billing.',
    action: 'Delete account',
    cancel: 'Keep my account',
  );
  if (!sure) return;
  try {
    await c.deleteAccount();
    if (context.mounted) toast(context, 'Your account was deleted');
  } catch (error) {
    if (context.mounted) await showError(context, error);
  }
}

class _StartFailed extends StatelessWidget {
  const _StartFailed({required this.retry});
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Nex30 could not open.', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: retry, child: const Text('Try again')),
      ],
    ),
  );
}
