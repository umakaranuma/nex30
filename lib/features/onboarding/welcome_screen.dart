import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/options.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import '../../services/goal_builder.dart';
import '../../state/app_controller.dart';
import 'resolution_grid.dart';
import 'setup_screen.dart';

const _difficulties = [
  'Busy schedule',
  'Forgetting',
  'Low energy',
  'Unclear steps',
  'Taking on too much',
];

const _times = [10, 20, 30, 60];

/// Three short screens that shape the app, then the plan. Every answer changes
/// something, and every screen can be skipped.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  static const _steps = 3;

  /// Opened again from "About me": save and go back, without starting over.
  late final bool _editing = ref.read(appProvider.notifier).onboardingDone;
  late final AboutMe _before = ref.read(appProvider).about;
  late final _areas = {..._before.areas};
  late final _obstacles = {
    for (final d in _before.difficulties)
      if (_difficulties.contains(d)) d,
  };
  late final _help = {
    for (final s in _before.support)
      if (Support.all.contains(s)) s,
  };
  late int? _minutes = _before.minutes;
  late String _nudge = ref.read(appProvider).overviewTime ?? '08:00';
  final _picked = <Resolution>[];
  final _own = TextEditingController();
  late final _otherObstacle = TextEditingController(
    text: _before.difficulties
        .where((d) => !_difficulties.contains(d))
        .join(', '),
  );
  bool _showAll = false;
  int _step = 0;
  bool _busy = false;

  @override
  void dispose() {
    _own.dispose();
    _otherObstacle.dispose();
    super.dispose();
  }

  AboutMe get _about {
    final other = _otherObstacle.text.trim();
    return AboutMe(
      areas: [..._areas],
      difficulties: [..._obstacles, if (other.isNotEmpty) other],
      minutes: _minutes,
      support: [..._help],
    );
  }

  List<Resolution> get _available {
    final all = catalog(includeDrinking: Env.drinkingSupport);
    final have = {for (final g in ref.read(appProvider).goals) g.resolution};
    return [
      for (final r in all)
        if (!have.contains(r.id)) r,
    ];
  }

  /// Adds what was typed. Commas separate several resolutions at once.
  void _addOwn() {
    final parts = [
      for (final p in _own.text.split(RegExp(r'[,;\n]')))
        if (p.trim().length >= 3) p.trim(),
    ];
    if (parts.isEmpty) return;
    for (final text in parts) {
      final title = goalTitle(text);
      if (_picked.any((r) => r.title.toLowerCase() == title.toLowerCase())) {
        showMessage(context, 'This resolution is already on your list.');
        continue;
      }
      if (!mentionsAlcohol(text)) {
        _picked.add(customResolution(text));
      } else if (Env.drinkingSupport) {
        if (!_picked.contains(drinking)) _picked.add(drinking);
      } else {
        showAppSheet<void>(
          context,
          (sheet) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('About this goal', style: sheet.texts.titleLarge),
              const SizedBox(height: Gap.s),
              const Text(unsupportedDrinking),
              const SizedBox(height: Gap.l),
              PrimaryButton(
                label: 'Got it',
                onPressed: () => Navigator.pop(sheet),
              ),
            ],
          ),
        );
        return;
      }
    }
    _own.clear();
    setState(() {});
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 0 && _own.text.trim().length >= 3) _addOwn();
    if (_step == _steps - 1) {
      _finish();
      return;
    }
    setState(() => _step++);
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    final app = ref.read(appProvider.notifier);
    final about = _about;
    await app.setAbout(about);
    if (about.wantsReminders || about.forgets) {
      if (await ref.read(notificationProvider).requestPermission()) {
        await app.setOverviewTime(_nudge);
      }
    }
    if (!mounted) return;
    if (_picked.isNotEmpty) {
      setState(() => _busy = false);
      context.push(
        '/plan',
        extra: [
          for (final r in _picked) SetupRequest(r, fromOnboarding: !_editing),
        ],
      );
      return;
    }
    if (_editing) {
      showMessage(context, 'Saved.');
    } else {
      await app.finishOnboarding();
      if (!mounted) return;
    }
    context.canPop() ? context.pop() : context.go('/today');
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.read(appProvider).today;
    // Late in the year, the year being planned is the next one.
    final year = today.month >= 11 ? today.year + 1 : today.year;
    final (title, hint) = switch (_step) {
      0 => (
        'What are your $year resolutions?',
        'Choose or customize what you want to improve.',
      ),
      1 => (
        'What usually stops you from staying consistent?',
        'This keeps your plan realistic.',
      ),
      _ => (
        'How should Nex30 support you?',
        'Choose any. Each one changes the app.',
      ),
    };

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _step > 0
              ? IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() => _step--),
                )
              : context.canPop()
              ? const BackButton()
              : null,
          title: const Text('Nex30'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: Gap.m),
              child: Text(
                // The plan screen is the last step.
                'Step ${_step + 1} of ${_steps + 1}',
                style: context.texts.bodySmall,
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xs),
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 0; i <= _steps; i++)
                      Expanded(
                        child: Container(
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i <= _step
                                ? context.colors.primary
                                : context.colors.border,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageWidth(
                  child: ListView(
                    key: ValueKey(_step),
                    padding: const EdgeInsets.all(Gap.l),
                    children: [
                      Text(title, style: context.texts.headlineSmall),
                      const SizedBox(height: Gap.xs),
                      Text(hint, style: context.texts.bodySmall),
                      const SizedBox(height: Gap.l),
                      ..._content(),
                    ],
                  ),
                ),
              ),
              PageWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PrimaryButton(
                        label: _step == _steps - 1 && _picked.isNotEmpty
                            ? 'See my plan'
                            : 'Continue',
                        busy: _busy,
                        onPressed: _next,
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          // Skipping keeps whatever was already saved.
                          TextButton(
                            onPressed: _busy ? null : _next,
                            child: const Text('Skip for now'),
                          ),
                          // Someone coming back can go straight to their
                          // account.
                          if (_step == 0 &&
                              !ref.watch(appProvider.select((d) => d.signedIn)))
                            TextButton(
                              onPressed: () => context.push('/login'),
                              child: const Text('I have an account'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content() => switch (_step) {
    0 => [
      TextField(
        key: const Key('resolution-search'),
        controller: _own,
        maxLength: 120,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: 'Search or type your own',
          prefixIcon: const Icon(Icons.search),
          counterText: '',
          suffixIcon: _own.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(_own.clear),
                ),
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _addOwn(),
      ),
      if (_own.text.trim().length >= 3)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _addOwn,
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('Use this as my resolution'),
          ),
        ),
      const SizedBox(height: Gap.card),
      SingleChildScrollView(
        key: const Key('area-filters'),
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final area in LifeArea.values)
              Padding(
                padding: const EdgeInsets.only(right: Gap.s),
                child: FilterChip(
                  avatar: _areas.contains(area)
                      ? null
                      : Icon(
                          areaIcon(area),
                          size: 18,
                          color: areaColor(context.colors, area),
                        ),
                  label: Text(area.label),
                  selected: _areas.contains(area),
                  onSelected: (on) => setState(
                    () => on ? _areas.add(area) : _areas.remove(area),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (_picked.any((r) => r.id.isEmpty)) ...[
        const SectionTitle('Your own'),
        _grid([
          for (final r in _picked)
            if (r.id.isEmpty) r,
        ]),
      ],
      ..._resolutionChoices(),
    ],
    1 => [
      OptionGrid(
        options: _difficulties,
        selected: _obstacles.contains,
        onTap: (v) => setState(
          () =>
              _obstacles.contains(v) ? _obstacles.remove(v) : _obstacles.add(v),
        ),
      ),
      const SizedBox(height: Gap.xs),
      TextField(
        controller: _otherObstacle,
        maxLength: 60,
        decoration: const InputDecoration(
          hintText: 'Something else (optional)',
          prefixIcon: Icon(Icons.edit_outlined),
          counterText: '',
        ),
      ),
      const SectionTitle('How much time can you give each day?'),
      OptionGrid(
        options: [for (final m in _times) '$m min', 'Not sure'],
        selected: (o) => o == (_minutes == null ? 'Not sure' : '$_minutes min'),
        onTap: (o) =>
            setState(() => _minutes = int.tryParse(o.split(' ').first)),
      ),
    ],
    _ => [
      OptionGrid(
        options: Support.all,
        selected: _help.contains,
        onTap: (v) =>
            setState(() => _help.contains(v) ? _help.remove(v) : _help.add(v)),
      ),
      if (_help.contains(Support.reminders) ||
          _obstacles.contains('Forgetting')) ...[
        const SizedBox(height: Gap.s),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _pickNudge,
            icon: const Icon(Icons.schedule),
            label: Text('Daily reminder at $_nudge'),
          ),
        ),
      ],
    ],
  };

  Future<void> _pickNudge() async {
    final parts = _nudge.split(':');
    final time = await pickTime(
      context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (time == null || !mounted) return;
    setState(() => _nudge = clockText(time));
  }

  List<Widget> _resolutionChoices() {
    final query = _own.text.trim().toLowerCase();
    final all = _available;
    final words = RegExp(r'[a-z0-9]+')
        .allMatches(query)
        .map((match) => match.group(0)!)
        .where(
          (word) =>
              word.length >= 3 &&
              !const {
                'want',
                'need',
                'like',
                'this',
                'that',
                'make',
                'some',
                'more',
                'year',
                'with',
                'into',
              }.contains(word),
        )
        .toList();
    final matching = query.isEmpty
        ? all
        : all.where((r) {
            final text = '${r.title} ${r.area.label}'.toLowerCase();
            return words.any(text.contains);
          }).toList();
    final recommended = [
      for (final r in matching)
        if (_areas.isEmpty || _areas.contains(r.area)) r,
    ];
    final more = [
      for (final r in matching)
        if (_areas.isNotEmpty && !_areas.contains(r.area)) r,
    ];
    final shown = query.isNotEmpty || _showAll
        ? recommended
        : recommended.take(_areas.isEmpty ? 6 : recommended.length).toList();
    return [
      if (query.isNotEmpty)
        SectionTitle(matching.isEmpty ? 'No matching ideas' : 'Matching ideas')
      else
        SectionTitle(_areas.isEmpty ? 'Explore ideas' : 'Suggested for you'),
      _grid([...shown, if (query.isNotEmpty) ...more]),
      if (query.isEmpty &&
          !_showAll &&
          (more.isNotEmpty || shown.length < recommended.length))
        TextButton.icon(
          onPressed: () => setState(() => _showAll = true),
          icon: const Icon(Icons.expand_more),
          label: const Text('Explore all resolutions'),
        ),
      if (query.isEmpty && _showAll && more.isNotEmpty) ...[
        const SizedBox(height: Gap.card),
        _grid(more),
      ],
    ];
  }

  Widget _grid(List<Resolution> resolutions) => ResolutionGrid(
    resolutions: resolutions,
    selected: _picked.contains,
    onTap: (r) => setState(
      () => _picked.contains(r) ? _picked.remove(r) : _picked.add(r),
    ),
  );
}
