import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/revenuecat_service.dart';
import '../core/widgets/share.dart';
import '../core/config/env.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'quote.dart';
import 'quote_card.dart';

class KuralApp extends StatefulWidget {
  const KuralApp({super.key});

  @override
  State<KuralApp> createState() => _KuralAppState();
}

class _KuralAppState extends State<KuralApp> {
  late final KuralController controller;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    controller = KuralController(
      client: Env.hasSupabase ? Supabase.instance.client : null,
    );
    controller.initialize();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => MaterialApp(
      title: 'Nex30',
      debugShowCheckedModeBanner: false,
      theme: kuralTheme(),
      home: !controller.ready
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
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
                    _Studio(controller: controller),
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
  String mood = 'daily';

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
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
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nex30',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Words for the moment you are in',
                    style: TextStyle(color: KuralColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Profile',
              onPressed: widget.showProfile,
              icon: const CircleAvatar(
                backgroundColor: KuralColors.raised,
                child: Icon(
                  Icons.person_outline_rounded,
                  color: KuralColors.accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Text(
          'How are you feeling?',
          style: TextStyle(
            fontSize: 13,
            color: KuralColors.muted,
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
                  avatar: Icon(
                    moodIcon(value),
                    size: 16,
                    color: value == mood
                        ? KuralColors.accent
                        : KuralColors.muted,
                  ),
                  label: Text(moodLabel(value)),
                  selected: value == mood,
                  onSelected: (_) {
                    if (value != 'daily' && !c.isPro) {
                      _showPro(context, c);
                      return;
                    }
                    setState(() => mood = value);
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
            const Expanded(child: _SectionTitle('Today’s thought')),
            Text(
              DateTime.now().day.toString().padLeft(2, '0'),
              style: const TextStyle(color: KuralColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        QuoteCard(
          quote: current,
          controller: c,
          featured: true,
          onStyle: () => _shareSheet(context, current, c),
          onDetails: () => _detailsSheet(context, current, c),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            const Expanded(child: _SectionTitle('Keep reading')),
            TextButton(
              onPressed: widget.showBrowse,
              child: const Text('See all'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final quote in trending) ...[
          QuoteCard(
            quote: quote,
            controller: c,
            onStyle: () => _shareSheet(context, quote, c),
            onDetails: () => _detailsSheet(context, quote, c),
          ),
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionTitle('Explore words'),
              const SizedBox(height: 5),
              Text(
                '${c.allVisible.length} thoughts to discover',
                style: const TextStyle(color: KuralColors.muted),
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
          child: list.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Text(
                      'No words found. Try another search or category.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: KuralColors.muted),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  itemCount: list.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: QuoteCard(
                      quote: list[i],
                      controller: c,
                      onStyle: () => _shareSheet(context, list[i], c),
                      onDetails: () => _detailsSheet(context, list[i], c),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _Studio extends StatefulWidget {
  const _Studio({required this.controller});
  final KuralController controller;
  @override
  State<_Studio> createState() => _StudioState();
}

class _StudioState extends State<_Studio> {
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.settings;
    final q = c.quoteFor(s.mood);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        const _SectionTitle('Widget Studio'),
        const SizedBox(height: 5),
        const Text(
          'Keep a thought close, all day.',
          style: TextStyle(color: KuralColors.muted),
        ),
        const SizedBox(height: 24),
        Container(
          height: 240,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF22374D), Color(0xFF111F32)],
            ),
            border: Border.all(color: KuralColors.line),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Center(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: switch (s.theme) {
                  'midnight' => const Color(0xFF111A2C),
                  'teal' => const Color(0xFF12404A),
                  _ => KuralColors.raised.withValues(alpha: .85),
                },
                border: Border.all(
                  color: KuralColors.muted.withValues(alpha: .4),
                ),
                borderRadius: BorderRadius.circular(19),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '✦  Nex30 widget',
                    style: TextStyle(
                      fontSize: 11,
                      color: KuralColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s.language == 'english'
                        ? (q?.english ?? '')
                        : (q?.tamil ?? ''),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: s.language == 'english'
                          ? 'PlusJakartaSans'
                          : switch (s.font) {
                              'baloo' => 'BalooThambi2',
                              'kavivanar' => 'Kavivanar',
                              _ => 'NotoSansTamil',
                            },
                      fontSize: 16,
                    ),
                  ),
                  if (s.language == 'bilingual') ...[
                    const SizedBox(height: 7),
                    Text(
                      q?.english ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: KuralColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        _Picker(
          'Language',
          const {
            'tamil': 'தமிழ்',
            'english': 'English',
            'bilingual': 'Bilingual',
          },
          s.language,
          (v) => _update(c, s.copyWith(language: v)),
        ),
        _Picker(
          'Tamil typography',
          const {
            'noto_sans': 'Noto Sans',
            'baloo': 'Baloo Thambi',
            'kavivanar': 'Kavivanar',
          },
          s.font,
          (v) => _update(c, s.copyWith(font: v)),
          locked: !c.isPro,
        ),
        _Picker(
          'Widget theme',
          const {
            'glass_dark': 'Deep glass',
            'midnight': 'Midnight',
            'teal': 'Ocean',
          },
          s.theme,
          (v) => _update(c, s.copyWith(theme: v)),
          locked: !c.isPro,
        ),
        _Picker(
          'Refresh rate',
          const {
            'daily': 'Daily',
            'three_hour': 'Every 3 hours',
            'hourly': 'Hourly',
          },
          s.refreshRate,
          (v) => _update(c, s.copyWith(refreshRate: v)),
          locked: !c.isPro,
        ),
        _Picker(
          'Widget mood',
          const {
            'daily': 'Daily',
            'sad': 'Sad',
            'focus': 'Focus',
            'calm': 'Calm',
          },
          s.mood,
          (v) => _update(c, s.copyWith(mood: v)),
          locked: !c.isPro,
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: primaryButtonStyle(),
          onPressed: () async {
            if (await c.widgetBridge.canPin()) {
              await c.widgetBridge.pin();
            } else if (context.mounted) {
              _infoSheet(
                context,
                'Add Nex30 to your screen',
                'Touch and hold your home screen, choose Widgets, then find Nex30. On iPhone, add it from the widget gallery. Availability on the lock screen depends on your device.',
              );
            }
          },
          icon: const Icon(Icons.add_to_home_screen_rounded),
          label: const Text('Add widget'),
        ),
      ],
    );
  }

  Future<void> _update(KuralController c, WidgetSettings settings) async {
    try {
      await c.updateSettings(settings);
    } on ProAccessRequired {
      if (mounted) _showPro(context, c);
    }
  }
}

class _Picker extends StatelessWidget {
  const _Picker(
    this.title,
    this.options,
    this.selected,
    this.onSelect, {
    this.locked = false,
  });
  final String title;
  final Map<String, String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  final bool locked;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (locked)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(
                  Icons.lock_outline,
                  size: 15,
                  color: KuralColors.accent,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in options.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: e.key == selected,
                onSelected: (_) => onSelect(e.key),
              ),
          ],
        ),
      ],
    ),
  );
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
        const _SectionTitle('Your space'),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: KuralColors.surface,
            border: Border.all(color: KuralColors.line),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 25,
                backgroundColor: KuralColors.accentDark,
                child: Icon(Icons.person_rounded, color: KuralColors.accent),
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
                      style: const TextStyle(
                        color: KuralColors.muted,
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
            onPressed: () => _accountSheet(context, c),
            child: const Text('Create account or sign in'),
          ),
        if (!c.isPro) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => _showPro(context, c),
            icon: const Icon(Icons.auto_awesome_rounded),
            label: const Text('Explore Nex30 Pro'),
          ),
        ],
        const SizedBox(height: 25),
        const _SectionTitle('Your library'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.favorite_border_rounded),
          title: const Text('Saved thoughts'),
          subtitle: Text('${c.favoriteIds.length} saved locally'),
          onTap: () => _infoSheet(
            context,
            'Saved thoughts',
            'Open Explore and select Saved to read your favorites.',
          ),
        ),
        if (c.isPro)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.collections_bookmark_outlined),
            title: const Text('Collections'),
            subtitle: Text('${c.collections.length} collections'),
            onTap: () => _collectionsSheet(context, c),
          ),
        const Divider(color: KuralColors.line),
        if (c.signedIn) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore_rounded),
            title: const Text('Restore purchases'),
            onTap: () async {
              try {
                await c.restorePurchases();
              } catch (e) {
                if (context.mounted) _error(context, e);
              }
            },
          ),
          if (c.billingAvailable)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.credit_card_outlined),
              title: const Text('Manage subscription'),
              onTap: () async {
                try {
                  final url = await c.subscriptionManagementUrl();
                  if (url == null) {
                    if (context.mounted) {
                      _infoSheet(
                        context,
                        'No active subscription',
                        'Your store has no subscription management link for this account.',
                      );
                    }
                  } else {
                    await launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.externalApplication,
                    );
                  }
                } catch (e) {
                  if (context.mounted) _error(context, e);
                }
              },
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Sign out'),
            onTap: c.signOut,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_outline_rounded),
            title: const Text('Delete account'),
            onTap: () => _confirmDelete(context, c),
          ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
  );
}

void _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
        child: child,
      ),
    ),
  ),
);

void _infoSheet(BuildContext context, String title, String body) => _sheet(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      _SectionTitle(title),
      const SizedBox(height: 12),
      Text(body, style: const TextStyle(color: KuralColors.muted, height: 1.5)),
      const SizedBox(height: 22),
      FilledButton(
        style: primaryButtonStyle(),
        onPressed: () => Navigator.pop(context),
        child: const Text('Got it'),
      ),
    ],
  ),
);

void _detailsSheet(BuildContext context, Quote quote, KuralController c) =>
    _sheet(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SectionTitle(
            quote.number == null
                ? 'About this quote'
                : 'Thirukkural ${quote.number}',
          ),
          const SizedBox(height: 14),
          Text(
            quote.tamil,
            style: const TextStyle(fontFamily: 'NotoSansTamil', fontSize: 18),
          ),
          const SizedBox(height: 12),
          Text(quote.english, style: const TextStyle(color: KuralColors.muted)),
          const SizedBox(height: 18),
          Text(quote.source),
          if (quote.id.startsWith('sagius-')) ...[
            const SizedBox(height: 8),
            const Text(
              'English selection: Sagius (CC BY 4.0). Tamil rendering: Nex30.',
              style: TextStyle(color: KuralColors.muted, fontSize: 12),
            ),
            TextButton(
              onPressed: () => launchUrl(
                Uri.parse('https://sagius.app/datasets/philosopher-quotes'),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('View source and license'),
            ),
          ],
          if (quote.chapterEnglish.isNotEmpty)
            Text(
              '${quote.bookEnglish} · ${quote.chapterEnglish}',
              style: const TextStyle(color: KuralColors.muted),
            ),
          if (c.isPro && c.collections.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Add to collection',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            for (final collection in c.collections)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bookmark_add_outlined),
                title: Text(collection.name),
                onTap: () async {
                  try {
                    await c.addToCollection(collection.id, quote);
                    if (context.mounted) Navigator.pop(context);
                  } catch (error) {
                    if (context.mounted) _error(context, error);
                  }
                },
              ),
          ],
        ],
      ),
    );

void _shareSheet(BuildContext context, Quote quote, KuralController c) =>
    _sheet(context, _ShareContent(quote: quote, controller: c));

class _ShareContent extends StatefulWidget {
  const _ShareContent({required this.quote, required this.controller});
  final Quote quote;
  final KuralController controller;
  @override
  State<_ShareContent> createState() => _ShareContentState();
}

class _ShareContentState extends State<_ShareContent> {
  final boundary = GlobalKey();
  String style = 'Ocean';
  bool watermark = true;

  @override
  Widget build(BuildContext context) {
    final pro = widget.controller.isPro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const _SectionTitle('Share this thought'),
        const SizedBox(height: 16),
        RepaintBoundary(
          key: boundary,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: switch (style) {
                  'Midnight' => [
                    const Color(0xFF253653),
                    const Color(0xFF0E192C),
                  ],
                  'Mist' => [const Color(0xFF315469), const Color(0xFF21404D)],
                  _ => [const Color(0xFF194451), const Color(0xFF17253D)],
                },
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (watermark)
                  const Text(
                    'Nex30',
                    style: TextStyle(
                      color: KuralColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                const SizedBox(height: 28),
                Text(
                  widget.quote.tamil,
                  style: const TextStyle(
                    fontFamily: 'NotoSansTamil',
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.quote.english,
                  style: const TextStyle(color: KuralColors.muted),
                ),
                const SizedBox(height: 18),
                Text(widget.quote.source, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final option in ['Ocean', 'Midnight', 'Mist'])
              ChoiceChip(
                label: Text(option),
                selected: style == option,
                onSelected: (_) {
                  if (!pro && option != 'Ocean') {
                    _showPro(context, widget.controller);
                    return;
                  }
                  setState(() => style = option);
                },
              ),
          ],
        ),
        if (pro)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: watermark,
            onChanged: (v) => setState(() => watermark = v),
            title: const Text('Show Nex30 mark'),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: primaryButtonStyle(),
          onPressed: () async {
            try {
              await shareImage(boundary, 'nex30-thought.png');
            } catch (e) {
              if (context.mounted) _error(context, e);
            }
          },
          icon: const Icon(Icons.ios_share_rounded),
          label: const Text('Share image'),
        ),
      ],
    );
  }
}

void _error(BuildContext context, Object error) =>
    _infoSheet(context, 'Something went wrong', '$error');

void _showPro(BuildContext context, KuralController c) =>
    _sheet(context, _ProContent(controller: c));

class _ProContent extends StatefulWidget {
  const _ProContent({required this.controller});
  final KuralController controller;
  @override
  State<_ProContent> createState() => _ProContentState();
}

class _ProContentState extends State<_ProContent> {
  bool loading = true;
  List<PlanOption> plans = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      plans = await widget.controller.plans();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const _SectionTitle('Make every word yours'),
      const SizedBox(height: 10),
      const Text(
        'Mood based quotes, personal collections, interactive widgets, more styles and faster refresh.',
        style: TextStyle(color: KuralColors.muted, height: 1.5),
      ),
      const SizedBox(height: 20),
      if (!widget.controller.signedIn)
        FilledButton(
          style: primaryButtonStyle(),
          onPressed: () {
            Navigator.pop(context);
            _accountSheet(context, widget.controller);
          },
          child: const Text('Create account to continue'),
        )
      else if (loading)
        const Center(child: CircularProgressIndicator())
      else if (plans.isEmpty)
        const Text(
          'Plans are not available on this device yet.',
          style: TextStyle(color: KuralColors.muted),
        )
      else
        for (final plan in plans)
          ListTile(
            title: Text(plan.title),
            subtitle: Text(plan.priceString),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () async {
              try {
                await widget.controller.purchase(plan);
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                if (context.mounted) _error(context, e);
              }
            },
          ),
      const SizedBox(height: 10),
      const Text(
        'Subscriptions renew unless canceled in your store. Pricing appears before purchase.',
        style: TextStyle(fontSize: 11, color: KuralColors.muted),
      ),
    ],
  );
}

void _accountSheet(BuildContext context, KuralController c) =>
    _sheet(context, _AccountContent(controller: c));

class _AccountContent extends StatefulWidget {
  const _AccountContent({required this.controller});
  final KuralController controller;
  @override
  State<_AccountContent> createState() => _AccountContentState();
}

class _AccountContentState extends State<_AccountContent> {
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  final name = TextEditingController();
  bool registering = false;
  bool resetting = false;
  bool codeSent = false;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
      if (mounted && widget.controller.signedIn) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      _SectionTitle(
        resetting
            ? 'Reset password'
            : registering
            ? 'Create your account'
            : 'Welcome back',
      ),
      const SizedBox(height: 7),
      Text(
        resetting
            ? 'We’ll email a recovery code for your Nex30 account.'
            : registering
            ? 'Verify your email to save and sync your words.'
            : 'Sign in to pick up where you left off.',
        style: const TextStyle(color: KuralColors.muted),
      ),
      const SizedBox(height: 20),
      if (registering) ...[
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        const SizedBox(height: 10),
      ],
      TextField(
        controller: email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email address'),
      ),
      const SizedBox(height: 10),
      if ((registering || resetting) && codeSent) ...[
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: '6 digit email code'),
        ),
        const SizedBox(height: 10),
      ],
      TextField(
        controller: password,
        obscureText: true,
        decoration: const InputDecoration(
          labelText: 'Password (at least 8 characters)',
        ),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(error!, style: const TextStyle(color: Color(0xFFFFB5B5))),
        ),
      const SizedBox(height: 16),
      FilledButton(
        style: primaryButtonStyle(),
        onPressed: busy
            ? null
            : () => _run(() async {
                if (registering && !codeSent) {
                  await widget.controller.sendRegistrationCode(email.text);
                  if (mounted) setState(() => codeSent = true);
                } else if (resetting && !codeSent) {
                  await widget.controller.sendPasswordReset(email.text);
                  if (mounted) setState(() => codeSent = true);
                } else if (resetting) {
                  await widget.controller.finishPasswordReset(
                    email.text,
                    code.text,
                    password.text,
                  );
                } else if (registering) {
                  await widget.controller.register(
                    email: email.text,
                    code: code.text,
                    password: password.text,
                    fullName: name.text,
                  );
                } else {
                  await widget.controller.signIn(email.text, password.text);
                }
              }),
        child: Text(
          busy
              ? 'Please wait…'
              : resetting
              ? (codeSent ? 'Set new password' : 'Send recovery code')
              : registering
              ? (codeSent ? 'Verify and create account' : 'Send email code')
              : 'Sign in',
        ),
      ),
      TextButton(
        onPressed: busy
            ? null
            : () => setState(() {
                registering = !registering;
                resetting = false;
                codeSent = false;
                error = null;
              }),
        child: Text(
          registering
              ? 'Already have an account? Sign in'
              : 'New here? Create an account',
        ),
      ),
      if (!registering)
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  resetting = !resetting;
                  codeSent = false;
                  error = null;
                }),
          child: Text(resetting ? 'Back to sign in' : 'Forgot password?'),
        ),
    ],
  );
}

void _collectionsSheet(BuildContext context, KuralController c) =>
    _sheet(context, _CollectionsContent(controller: c));

class _CollectionsContent extends StatefulWidget {
  const _CollectionsContent({required this.controller});
  final KuralController controller;
  @override
  State<_CollectionsContent> createState() => _CollectionsContentState();
}

class _CollectionsContentState extends State<_CollectionsContent> {
  final name = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const _SectionTitle('Collections'),
      const SizedBox(height: 12),
      for (final collection in widget.controller.collections)
        ListTile(
          title: Text(collection.name),
          leading: const Icon(Icons.bookmark_outline_rounded),
        ),
      TextField(
        controller: name,
        decoration: const InputDecoration(hintText: 'New collection name'),
      ),
      const SizedBox(height: 12),
      FilledButton(
        style: primaryButtonStyle(),
        onPressed: () async {
          if (name.text.trim().isEmpty) return;
          try {
            await widget.controller.createCollection(name.text);
            if (mounted) setState(() => name.clear());
          } catch (e) {
            if (context.mounted) _error(context, e);
          }
        },
        child: const Text('Create collection'),
      ),
    ],
  );
}

void _confirmDelete(BuildContext context, KuralController c) => _sheet(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const _SectionTitle('Delete your account?'),
      const SizedBox(height: 12),
      const Text(
        'Your Nex30 account and synced data will be permanently removed. This cannot be undone. If you have a store subscription, cancel it separately in Manage subscription first; deleting this account does not cancel store billing.',
        style: TextStyle(color: KuralColors.muted),
      ),
      const SizedBox(height: 22),
      FilledButton(
        style: primaryButtonStyle(),
        onPressed: () async {
          try {
            await c.deleteAccount();
            if (context.mounted) Navigator.pop(context);
          } catch (e) {
            if (context.mounted) _error(context, e);
          }
        },
        child: const Text('Delete account'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Keep my account'),
      ),
    ],
  ),
);
