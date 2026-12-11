import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'kural_controller.dart';
import 'kural_theme.dart';
import 'lock_screen.dart';
import 'plan_card.dart';
import 'pro_sheet.dart';
import 'quote.dart';
import 'sheets.dart';
import 'widget_designs.dart';

class WidgetStudio extends StatefulWidget {
  const WidgetStudio({super.key, required this.controller});
  final KuralController controller;
  @override
  State<WidgetStudio> createState() => _WidgetStudioState();
}

class _WidgetStudioState extends State<WidgetStudio> {
  KuralController get c => widget.controller;

  String _font(String id) => switch (id) {
    'baloo' => 'BalooThambi2',
    'kavivanar' => 'Kavivanar',
    _ => 'NotoSansTamil',
  };

  Future<void> _update(WidgetSettings settings) async {
    try {
      await c.updateSettings(settings);
    } on ProAccessRequired {
      if (mounted) showPro(context, c);
    }
  }

  Future<void> _addWidget() async {
    var offered = false;
    try {
      offered = await c.widgetBridge.pin();
    } catch (error) {
      debugPrint('Could not offer the widget: $error');
    }
    if (!offered && mounted) {
      await showInfo(
        context,
        'Add Nex30 to your home screen',
        'Touch and hold an empty spot on your home screen, choose Widgets, '
            'then find Nex30. On iPhone, tap Edit, then Add Widget.',
      );
    }
  }

  WidgetPreview _preview(WidgetDesign design, {bool compact = false}) {
    final settings = c.settings;
    final quote = c.quoteFor(settings.mood);
    return WidgetPreview(
      design: design,
      tamil: quote?.tamil ?? '',
      english: quote?.english ?? '',
      author: quote?.tamilSource ?? '',
      mood: c.isPro ? settings.mood : null,
      language: settings.language,
      fontFamily: _font(settings.font),
      compact: compact,
    );
  }

  void _chooseDesign(WidgetDesign design) {
    if (!design.pro || c.isPro) {
      _update(c.settings.copyWith(theme: design.id));
      return;
    }
    // Let the reader see it at full size before asking them to pay.
    showSheet<void>(
      context,
      Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionTitle('${design.name} design'),
            const SizedBox(height: 16),
            _preview(design),
            const SizedBox(height: 14),
            Text(
              '${design.name} and ${widgetDesigns.length - 2} more designs '
              'come with Nex30 Pro.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colors.muted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: primaryButtonStyle(),
              onPressed: () {
                final root = Navigator.of(sheet).context;
                Navigator.pop(sheet);
                showPro(root, c);
              },
              icon: const Icon(Icons.lock_open_rounded),
              label: const Text('Unlock with Pro'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = c.settings;
    final selected = c.isPro ? designById(s.theme) : widgetDesigns.first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        const SectionTitle('Widget Studio'),
        const SizedBox(height: 5),
        Text(
          'Keep a thought close, all day.',
          style: TextStyle(color: context.colors.muted),
        ),
        const SizedBox(height: 20),
        _preview(selected),
        NextThought(controller: c),
        const SizedBox(height: 6),
        FilledButton.icon(
          style: primaryButtonStyle(),
          onPressed: _addWidget,
          icon: const Icon(Icons.add_to_home_screen_rounded),
          label: const Text('Add to home screen'),
        ),
        const SizedBox(height: 14),
        LockScreenCard(
          lockScreen: c.lockScreen,
          pro: c.isPro,
          onUnlock: () => showPro(context, c),
        ),
        const SizedBox(height: 24),
        const Text('Designs', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final design in widgetDesigns)
                  SizedBox(
                    width: width,
                    child: _DesignTile(
                      design: design,
                      preview: _preview(design, compact: true),
                      selected: design.id == selected.id,
                      locked: design.pro && !c.isPro,
                      onTap: () => _chooseDesign(design),
                    ),
                  ),
              ],
            );
          },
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
          (v) => _update(s.copyWith(language: v)),
        ),
        _Picker(
          'Tamil typography',
          const {
            'noto_sans': 'Noto Sans',
            'baloo': 'Baloo Thambi',
            'kavivanar': 'Kavivanar',
          },
          s.font,
          (v) => _update(s.copyWith(font: v)),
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
          (v) => _update(s.copyWith(refreshRate: v)),
          locked: !c.isPro,
        ),
        _Picker(
          'Mood on widget and lock screen',
          {for (final m in moods) m: '${moodEmoji(m)} ${moodLabel(m)}'},
          s.mood,
          (v) => _update(s.copyWith(mood: v)),
          locked: !c.isPro,
        ),
        if (!c.isPro) PlanCard(controller: c),
      ],
    );
  }
}

class _DesignTile extends StatelessWidget {
  const _DesignTile({
    required this.design,
    required this.preview,
    required this.selected,
    required this.locked,
    required this.onTap,
  });
  final WidgetDesign design;
  final Widget preview;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: locked ? '${design.name}, needs Pro' : design.name,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(
            width: 2,
            color: selected ? context.colors.accent : Colors.transparent,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            ExcludeSemantics(child: SizedBox(height: 76, child: preview)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    design.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (locked)
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 15,
                    color: context.colors.accent,
                  )
                else if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: 15,
                    color: context.colors.accent,
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Explains the lock screen, asks for permission only after the reader says
/// yes, and says plainly when the phone is still blocking it.
class LockScreenCard extends StatefulWidget {
  const LockScreenCard({
    super.key,
    required this.lockScreen,
    required this.pro,
    required this.onUnlock,
  });
  final LockScreen lockScreen;
  final bool pro;
  final VoidCallback onUnlock;
  @override
  State<LockScreenCard> createState() => _LockScreenCardState();
}

class _LockScreenCardState extends State<LockScreenCard>
    with WidgetsBindingObserver {
  LockScreenStatus status = LockScreenStatus.off;
  bool busy = false;

  LockScreen get lock => widget.lockScreen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The reader may be coming back from the phone's settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  Future<void> _reload() async {
    if (!lock.supported) return;
    try {
      await lock.refresh();
      final next = await lock.status();
      if (mounted) setState(() => status = next);
    } catch (error) {
      debugPrint('Lock screen status is unavailable: $error');
    }
  }

  Future<void> _toggle(bool on) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!on) {
        final next = await lock.disable();
        if (mounted) setState(() => status = next);
        return;
      }
      if (!await lock.allowed()) {
        if (!mounted) return;
        final agreed = await confirm(
          context,
          title: 'Show it on your lock screen?',
          body:
              'Your phone will ask to allow notifications. Nex30 uses this for '
              'one quiet card with today’s thought: no sound, no vibration and '
              'no promotions. You can turn it off here at any time.',
          action: 'Continue',
          cancel: 'Not now',
        );
        if (!agreed) return;
      }
      final next = await lock.enable();
      if (!mounted) return;
      setState(() => status = next);
      if (next == LockScreenStatus.on) {
        await _explainIconsOnly('Turned on');
      } else if (next == LockScreenStatus.blocked) {
        await _askForSettings();
      }
    } catch (error) {
      if (mounted) await showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Many phones show lock screen notifications as icons by default, and only
  /// the reader can change that.
  Future<void> _explainIconsOnly(String title) async {
    final open = await confirm(
      context,
      title: title,
      body:
          'Lock your phone to check. If you only see a ✦ icon, your phone is '
          'set to show icons, and only you can change that:\n\n'
          'Motorola: touch and hold the lock screen › Customize lock screen › '
          'notification style › List\n'
          'Samsung: Notifications › Lock screen › Cards\n'
          'Pixel: Notifications › Notifications on lock screen › Full list\n'
          'Other phones: look for Lock screen under Notifications',
      action: 'Open settings',
      cancel: 'Done',
    );
    if (open) await lock.openLockScreenSettings();
  }

  Future<void> _askForSettings() async {
    final open = await confirm(
      context,
      title: 'Notifications are off',
      body:
          'Your phone is blocking Nex30, so the thought cannot appear. In '
          'Settings, turn notifications on, then come back here.',
      action: 'Open settings',
      cancel: 'Leave it off',
    );
    if (open) {
      await lock.openSettings();
    } else {
      final next = await lock.disable();
      if (mounted) setState(() => status = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final iPhone = defaultTargetPlatform == TargetPlatform.iOS;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border.all(color: context.colors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.lock_clock_outlined,
                color: context.colors.accent,
                size: 22,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'On your lock screen',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (lock.supported)
                Switch(
                  value: status != LockScreenStatus.off,
                  onChanged: busy ? null : _toggle,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            !lock.supported
                ? iPhone
                      ? 'Touch and hold your lock screen, tap Customise, choose '
                            'Lock Screen, then add the Nex30 widget.'
                      : 'Available on Android phones and iPhone.'
                : switch (status) {
                    LockScreenStatus.on =>
                      widget.pro
                          ? 'On. Expand the card on your lock screen to pick '
                                'a mood or see the next thought.'
                          : 'On. Today’s thought appears when your phone is '
                                'locked.',
                    LockScreenStatus.blocked =>
                      'Waiting: notifications are blocked for Nex30.',
                    _ => 'Read today’s thought without unlocking your phone.',
                  },
            style: TextStyle(color: context.colors.muted, fontSize: 12),
          ),
          if (lock.supported && !widget.pro)
            TextButton.icon(
              onPressed: widget.onUnlock,
              icon: const Icon(Icons.lock_outline_rounded, size: 16),
              label: const Text('Moods and Next on the lock screen'),
            ),
          if (lock.supported && status != LockScreenStatus.off)
            Wrap(
              children: [
                if (status == LockScreenStatus.blocked)
                  TextButton(
                    onPressed: lock.openSettings,
                    child: const Text('Open settings'),
                  ),
                if (status == LockScreenStatus.on)
                  TextButton(
                    onPressed: () => _explainIconsOnly('Only seeing an icon?'),
                    child: const Text('Only seeing an icon?'),
                  ),
              ],
            ),
        ],
      ),
    );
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
            Flexible(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (locked)
              Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(
                  Icons.lock_outline,
                  size: 15,
                  color: context.colors.accent,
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
                avatar: locked && e.key != selected
                    ? const Icon(Icons.lock_outline_rounded, size: 14)
                    : null,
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
