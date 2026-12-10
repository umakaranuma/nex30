import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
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

  /// Resolutions for the chosen areas, or all of them when none was chosen.
  List<Resolution> get _suggestions {
    final all = catalog(includeDrinking: Env.drinkingSupport);
    // Coming back later, do not offer what they already have.
    final have = {for (final g in ref.read(appProvider).goals) g.resolution};
    return [
      for (final r in all)
        if ((_areas.isEmpty || _areas.contains(r.area)) && !have.contains(r.id))
          r,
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
      } else if (!_picked.contains(drinking)) {
        setState(() => _picked.add(drinking));
      }
    } else {
      setState(() => _picked.add(customResolution(text, _areas.firstOrNull)));
    }
    _own.clear();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 1) _addOwn();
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
        'What changes would make this year feel successful?',
        'Pick some, or write your own.',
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
      for (final r in _suggestions)
        _choice(
          r,
          _picked.contains(r),
          () => setState(
            () => _picked.contains(r) ? _picked.remove(r) : _picked.add(r),
          ),
        ),
      for (final r in _picked)
        if (r.id.isEmpty)
          _choice(r, true, () => setState(() => _picked.remove(r))),
      const SizedBox(height: Gap.s),
      TextField(
        controller: _own,
        maxLength: 60,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: 'Something of your own',
          counterText: '',
          suffixIcon: IconButton(
            tooltip: 'Add my own',
            icon: const Icon(Icons.add),
            onPressed: _addOwn,
          ),
        ),
        onSubmitted: (_) => _addOwn(),
      ),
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

  Widget _choice(Resolution r, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.s),
    child: Semantics(
      selected: selected,
      child: AppCard(
        borderColor: selected ? context.colors.accent : null,
        onTap: onTap,
        child: Row(
          children: [
            Text(r.area.emoji, style: context.texts.titleLarge),
            const SizedBox(width: Gap.card),
            Expanded(child: Text(r.title, style: context.texts.titleSmall)),
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected
                  ? context.colors.accent
                  : context.colors.textMuted,
              semanticLabel: selected ? 'Selected' : 'Not selected',
            ),
          ],
        ),
      ),
    ),
  );
}
