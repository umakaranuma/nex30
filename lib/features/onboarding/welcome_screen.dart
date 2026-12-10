import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import '../../services/goal_builder.dart';
import '../../state/app_controller.dart';
import 'resolution_tile.dart';
import 'setup_screen.dart';

const _difficulties = [
  'Busy schedule',
  'Forgetting',
  'Low energy',
  'Unclear steps',
  'Taking on too much',
];

const _support = [
  'Gentle reminders',
  'Clear daily steps',
  'Weekly planning',
  'Progress reviews',
];

/// Gets to know the person before asking them to plan anything: one friendly
/// question per screen, and every one of them can be skipped.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  static const _steps = 6;

  late final AboutMe _before = ref.read(appProvider).about;
  late final _areas = {..._before.areas};
  late final _obstacles = {..._before.difficulties};
  late final _help = {..._before.support};
  late int? _minutes = _before.minutes;
  final _picked = <Resolution>[];
  final _first = <Resolution>{};
  final _own = TextEditingController();
  final _otherObstacle = TextEditingController();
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

  /// Interests affect ordering, but never prevent someone finding another goal.
  List<Resolution> get _available {
    final all = catalog(includeDrinking: Env.drinkingSupport);
    final have = {for (final g in ref.read(appProvider).goals) g.resolution};
    return [
      for (final r in all)
        if (!have.contains(r.id)) r,
    ];
  }

  int get _room {
    final data = ref.read(appProvider);
    if (data.isPro) return 99;
    final room = AppConfig.freeActiveGoals - data.activeGoals.length;
    return room < 0 ? 0 : room;
  }

  void _addOwn() {
    final text = _own.text.trim();
    if (text.length < 3) return;
    final title = goalTitle(text);
    if (_picked.any((r) => r.title.toLowerCase() == title.toLowerCase())) {
      showMessage(context, 'This resolution is already on your list.');
      return;
    }
    if (mentionsAlcohol(text)) {
      if (!Env.drinkingSupport) {
        showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            content: const Text(unsupportedDrinking),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      } else if (!_picked.contains(drinking)) {
        setState(() => _picked.add(drinking));
      }
    } else {
      setState(() => _picked.add(customResolution(text)));
    }
    _own.clear();
    setState(() {});
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 1 && _picked.isEmpty && _own.text.trim().length >= 3) {
      _addOwn();
      if (_picked.isEmpty) return;
    }
    // With nothing chosen there is nothing to put in order.
    if (_step == _steps - 1 || (_step == _steps - 2 && _picked.isEmpty)) {
      _finish();
      return;
    }
    setState(() {
      _step++;
      if (_step == _steps - 1) _suggestFirst();
    });
  }

  /// Keeps their choices that still apply, otherwise ticks a sensible start.
  void _suggestFirst() {
    _first.removeWhere((r) => !_picked.contains(r));
    if (_first.isEmpty && _room > 0) _first.add(_picked.first);
  }

  void _helpMeChoose() {
    final one = _about.overloaded || (_minutes ?? 30) <= 10;
    final count = one ? 1 : 2;
    setState(() {
      _first
        ..clear()
        ..addAll(_picked.take(count < _room ? count : _room));
    });
    showMessage(
      context,
      one
          ? 'Start with one. You can add the next when this feels easy.'
          : 'Two is plenty to begin with. The rest will wait.',
    );
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    final app = ref.read(appProvider.notifier);
    final first = [
      for (final r in _picked)
        if (_first.contains(r)) r,
    ];
    await app.setAbout(_about);
    await app.saveForLater([
      for (final r in _picked)
        if (!first.contains(r)) savedForLater(r),
    ]);
    if (!mounted) return;
    if (first.isEmpty) {
      context.go('/start');
    } else {
      context.go(
        '/setup',
        extra: [for (final r in first) SetupRequest(r, fromOnboarding: true)],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, hint) = switch (_step) {
      0 => ('What would you like to improve this year?', 'Choose any.'),
      1 => (
        'What would you like to work towards?',
        'Search ideas or add any resolution in your own words.',
      ),
      2 => (
        'What usually makes it difficult to stay consistent?',
        'This helps us keep your plan realistic.',
      ),
      3 => (
        'How much time can you realistically give yourself?',
        'A day, on average.',
      ),
      4 => ('How would you like us to support you?', 'Choose any.'),
      _ => (
        'Which would you like to start with?',
        'The others are saved for later.',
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
          title: Semantics(
            label: 'Question ${_step + 1} of $_steps',
            child: LinearProgressIndicator(
              value: (_step + 1) / _steps,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: context.colors.border,
            ),
          ),
          actions: [
            if (_step < _steps - 1)
              TextButton(onPressed: _skip, child: const Text('Skip')),
            const SizedBox(width: Gap.s),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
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
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.m),
                child: SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: _step < _steps - 1
                        ? 'Continue'
                        : _first.isEmpty
                        ? 'Save for later'
                        : 'Plan these',
                    busy: _busy,
                    onPressed: _next,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Clears this screen's answer and moves on.
  void _skip() {
    switch (_step) {
      case 0:
        _areas.clear();
      case 2:
        _obstacles.clear();
        _otherObstacle.clear();
      case 3:
        _minutes = null;
      case 4:
        _help.clear();
    }
    _own.clear();
    _next();
  }

  List<Widget> _content() => switch (_step) {
    0 => [
      _chips<LifeArea>(
        LifeArea.values,
        _areas,
        (a) => '${a.emoji}  ${a.label}',
      ),
    ],
    1 => [
      TextField(
        key: const Key('resolution-search'),
        controller: _own,
        maxLength: 60,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: 'Search or write your own resolution',
          hintText: 'What do you want to change?',
          prefixIcon: const Icon(Icons.search),
          counterText: '',
          suffixIcon: _own.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _own.clear();
                    setState(() {});
                  },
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
      for (final r in _picked)
        if (r.id.isEmpty)
          _choice(r, true, () => setState(() => _picked.remove(r))),
      ..._resolutionChoices(),
    ],
    2 => [
      _chips<String>(_difficulties, _obstacles, (d) => d),
      const SizedBox(height: Gap.m),
      TextField(
        controller: _otherObstacle,
        maxLength: 60,
        decoration: const InputDecoration(
          hintText: 'Something else (optional)',
          counterText: '',
        ),
      ),
    ],
    3 => [
      Wrap(
        spacing: Gap.s,
        runSpacing: Gap.s,
        children: [
          for (final m in const [10, 20, 30, 60, null])
            ChoiceChip(
              label: Text(m == null ? 'Choose later' : '$m minutes'),
              selected: _minutes == m,
              onSelected: (_) => setState(() => _minutes = m),
            ),
        ],
      ),
    ],
    4 => [_chips<String>(_support, _help, (s) => s)],
    _ => [
      for (final r in _picked)
        _choice(r, _first.contains(r), () {
          if (!_first.contains(r) && _first.length >= _room) {
            showMessage(
              context,
              'The free plan runs ${numberWord(AppConfig.freeActiveGoals)} at '
              'a time. The rest are saved for later.',
            );
            return;
          }
          setState(() => _first.contains(r) ? _first.remove(r) : _first.add(r));
        }),
      TextButton.icon(
        onPressed: _helpMeChoose,
        icon: const Icon(Icons.lightbulb_outline),
        label: const Text('Help me choose'),
      ),
    ],
  };

  Widget _chips<T>(List<T> all, Set<T> chosen, String Function(T) label) =>
      Wrap(
        spacing: Gap.s,
        runSpacing: Gap.s,
        children: [
          for (final value in all)
            FilterChip(
              label: Text(label(value)),
              selected: chosen.contains(value),
              onSelected: (on) =>
                  setState(() => on ? chosen.add(value) : chosen.remove(value)),
            ),
        ],
      );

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
      for (final r in shown) _toggleChoice(r),
      if (query.isNotEmpty)
        for (final r in more) _toggleChoice(r),
      if (query.isEmpty &&
          !_showAll &&
          (more.isNotEmpty || shown.length < recommended.length))
        TextButton.icon(
          onPressed: () => setState(() => _showAll = true),
          icon: const Icon(Icons.expand_more),
          label: const Text('Explore all resolutions'),
        ),
      if (query.isEmpty && _showAll)
        for (final r in more) _toggleChoice(r),
    ];
  }

  Widget _toggleChoice(Resolution r) => _choice(
    r,
    _picked.contains(r),
    () => setState(
      () => _picked.contains(r) ? _picked.remove(r) : _picked.add(r),
    ),
  );

  Widget _choice(Resolution r, bool selected, VoidCallback onTap) =>
      ResolutionTile(
        area: r.area,
        title: r.title,
        selected: selected,
        showSelection: true,
        onTap: onTap,
      );
}
