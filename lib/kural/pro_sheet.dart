import 'package:flutter/material.dart';

import '../services/revenuecat_service.dart';
import 'account_sheet.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'sheets.dart';

/// The planned prices in US dollars, listed until the store answers. The store's
/// own price, in the reader's currency, replaces them and is what is charged.
/// Keep them the same as the base plans in Play Console.
const _listPrices = [
  PlanOption(kind: PlanKind.monthly, priceString: r'$4.99', price: 4.99),
  PlanOption(
    kind: PlanKind.quarter,
    priceString: r'$12.99',
    price: 12.99,
    perMonth: r'$4.33',
    trialDays: 7,
  ),
  PlanOption(
    kind: PlanKind.annual,
    priceString: r'$29.99',
    price: 29.99,
    perMonth: r'$2.50',
    trialDays: 7,
  ),
];

/// What the offer leads with. The full list is on the Profile's plan card.
const _highlights = [
  (Icons.menu_book_rounded, 'Every line of all nine books'),
  (Icons.mood_rounded, 'Your mood, on the app and widget'),
  (Icons.autorenew_rounded, 'A new thought whenever you want'),
  (Icons.collections_bookmark_rounded, 'Collections and Tanglish search'),
  (Icons.palette_rounded, '7 more designs and Tamil fonts'),
];

/// Its own sheet, not [showSheet]: the subscribe button stays in view while the
/// rest scrolls behind it.
void showPro(BuildContext context, KuralController controller) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ProContent(controller: controller),
    );

class _ProContent extends StatefulWidget {
  const _ProContent({required this.controller});
  final KuralController controller;
  @override
  State<_ProContent> createState() => _ProContentState();
}

class _ProContentState extends State<_ProContent> {
  bool loading = true;
  bool buying = false;
  List<PlanOption> plans = [];
  PlanKind chosen = PlanKind.annual;

  KuralController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!loading) setState(() => loading = true);
    try {
      plans = await c.plans();
      if (plans.isEmpty) {
        debugPrint(
          c.billingAvailable
              ? 'RevenueCat has no current offering with packages.'
              : 'REVENUECAT_PUBLIC_GOOGLE_KEY is empty in env.json.',
        );
      }
    } catch (error) {
      debugPrint('Plans could not be loaded: $error');
    }
    if (!mounted) return;
    setState(() {
      loading = false;
      if (plans.isNotEmpty && !plans.any((p) => p.kind == chosen)) {
        chosen = plans.first.kind;
      }
    });
  }

  /// The store's plans, or the planned ones while it has not answered.
  List<PlanOption> get _shown => plans.isEmpty ? _listPrices : plans;

  /// What a longer plan saves against paying monthly, in percent.
  int? _saving(PlanOption option) {
    final months = switch (option.kind) {
      PlanKind.monthly => 1,
      PlanKind.quarter => 3,
      PlanKind.annual => 12,
    };
    final monthly = _shown.where((p) => p.kind == PlanKind.monthly).firstOrNull;
    if (months == 1 || monthly == null || monthly.price <= 0) return null;
    final saving = ((1 - option.price / (monthly.price * months)) * 100)
        .floor();
    return saving >= 5 ? saving : null;
  }

  Widget _planCard(PlanOption option) {
    final colors = context.colors;
    final selected = option.kind == chosen;
    final saving = _saving(option);
    final radius = BorderRadius.circular(16);
    final muted = TextStyle(color: colors.muted, fontSize: 12);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          key: ValueKey(option.kind),
          color: selected ? colors.accentSoft : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: selected ? colors.accent : colors.line,
              width: 1.5,
            ),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: () => setState(() => chosen = option.kind),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 22,
                    color: selected ? colors.accent : colors.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              option.title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (saving != null) _savingBadge(saving),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(_note(option), style: muted),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        option.priceString,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text('per ${option.cycle}', style: muted),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One line under a plan's name: the trial, then the monthly worth.
  String _note(PlanOption option) {
    final perMonth = option.kind == PlanKind.monthly ? null : option.perMonth;
    final parts = [
      if (option.trialDays > 0) '${option.trialDays} days free',
      if (perMonth != null) '$perMonth a month',
    ];
    return parts.isEmpty ? 'Billed every ${option.cycle}' : parts.join(' · ');
  }

  Widget _savingBadge(int saving) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: context.colors.accent,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      'Save $saving%',
      style: TextStyle(
        color: Theme.of(context).colorScheme.onPrimary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  void _account({required bool registering}) {
    final root = Navigator.of(context).context;
    Navigator.pop(context);
    showAccountSheet(root, c, registering: registering);
  }

  Future<void> _buy(PlanOption plan) async {
    setState(() => buying = true);
    final root = Navigator.of(context).context;
    try {
      final purchased = await c.purchase(plan);
      if (!mounted) return;
      if (!purchased) return;
      Navigator.pop(context);
      if (!root.mounted) return;
      if (c.isPro) {
        toast(root, 'Welcome to Nex30 Pro');
      } else {
        await showInfo(
          root,
          'Payment received',
          'Pro will switch on shortly. If it does not, use Restore purchases '
              'on your Profile.',
        );
      }
    } catch (error) {
      if (mounted) await showError(context, error);
    } finally {
      if (mounted) setState(() => buying = false);
    }
  }

  Future<void> _restore() async {
    try {
      final restored = await c.restorePurchases();
      if (!mounted) return;
      if (restored) {
        Navigator.pop(context);
      } else {
        await showInfo(
          context,
          'Nothing to restore',
          'Your store account has no active Nex30 subscription.',
        );
      }
    } catch (error) {
      if (mounted) await showError(context, error);
    }
  }

  Widget _header() {
    final colors = context.colors;
    return Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors.hero,
            ),
            border: Border.all(color: colors.heroLine),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Icons.auto_awesome_rounded, color: colors.accent),
        ),
        const SizedBox(height: 10),
        const Text(
          'Nex30 Pro',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        Text(
          'More wisdom, shaped to your day',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.muted),
        ),
      ],
    );
  }

  Widget _highlight(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      children: [
        Icon(icon, size: 18, color: context.colors.accent),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );

  /// The button, what it will charge, and the store's small print.
  Widget _checkout() {
    final plan = _shown.where((p) => p.kind == chosen).firstOrNull;
    final onSale = plans.isNotEmpty;
    final muted = context.colors.muted;
    final fine = TextStyle(fontSize: 11, color: muted);
    final terms = plan == null
        ? 'Subscriptions renew unless canceled in your store.'
        : '${plan.priceString} per ${plan.cycle}'
              '${plan.trialDays > 0 ? ' after the free trial' : ''}. '
              'Renews until canceled in your store.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!loading && !onSale) ...[
          Text(
            'Checkout is not available yet. Prices are in US dollars.',
            textAlign: TextAlign.center,
            style: fine,
          ),
          const SizedBox(height: 8),
        ],
        if (!c.signedIn)
          FilledButton(
            style: primaryButtonStyle(),
            onPressed: () => _account(registering: true),
            child: const Text('Create account to continue'),
          )
        else if (plan != null && onSale)
          FilledButton(
            style: primaryButtonStyle(),
            onPressed: buying ? null : () => _buy(plan),
            child: Text(
              buying
                  ? 'Please wait…'
                  : plan.trialDays > 0
                  ? 'Start ${plan.trialDays} days free'
                  : 'Subscribe for ${plan.priceString} per ${plan.cycle}',
            ),
          )
        else if (!loading && c.billingAvailable)
          FilledButton(
            style: primaryButtonStyle(),
            onPressed: _load,
            child: const Text('Try again'),
          ),
        const SizedBox(height: 8),
        Text(terms, textAlign: TextAlign.center, style: fine),
        TextButtonTheme(
          data: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: muted,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 12,
              ),
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.center,
            children: [
              if (!c.signedIn)
                TextButton(
                  onPressed: () => _account(registering: false),
                  child: const Text('Already have an account? Sign in'),
                )
              else if (c.billingAvailable)
                TextButton(
                  onPressed: buying ? null : _restore,
                  child: const Text('Restore purchases'),
                ),
              const LegalLinks(),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // On a short screen, or with very large text, a fixed footer would leave no
    // room for the plans, so it scrolls with them instead.
    final height = MediaQuery.sizeOf(context).height;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final pinned = height / textScale > 640;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(),
                  const SizedBox(height: 18),
                  for (final (icon, text) in _highlights)
                    _highlight(icon, text),
                  const SizedBox(height: 11),
                  const Text(
                    'Choose your plan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    for (final option in _shown) _planCard(option),
                  Text(
                    'Your daily thought, the first chapters of every book, '
                    'saved and sharing stay free.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.muted, fontSize: 11),
                  ),
                  if (!pinned) ...[const SizedBox(height: 14), _checkout()],
                ],
              ),
            ),
          ),
          if (pinned)
            Container(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 6),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              ),
              child: _checkout(),
            ),
        ],
      ),
    );
  }
}
