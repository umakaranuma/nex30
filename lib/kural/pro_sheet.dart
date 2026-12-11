import 'package:flutter/material.dart';

import '../services/revenuecat_service.dart';
import 'account_sheet.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'plan_card.dart';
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

void showPro(BuildContext context, KuralController controller) =>
    showSheet<void>(context, _ProContent(controller: controller));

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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          key: ValueKey(option.kind),
          color: selected ? colors.accentSoft : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: selected ? colors.accent : colors.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: () => setState(() => chosen = option.kind),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              option.title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (saving != null)
                              Text(
                                'Save $saving%',
                                style: TextStyle(
                                  color: colors.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          option.summary,
                          style: TextStyle(color: colors.muted, fontSize: 12),
                        ),
                        if (option.trialDays > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${option.trialDays} days free trial',
                            style: TextStyle(
                              color: colors.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        option.priceString,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'per ${option.cycle}',
                        style: TextStyle(color: colors.muted, fontSize: 12),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final plan = _shown.where((p) => p.kind == chosen).firstOrNull;
    final onSale = plans.isNotEmpty;
    final muted = context.colors.muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SectionTitle('Nex30 Pro'),
        const SizedBox(height: 4),
        Text('Choose your plan', style: TextStyle(color: muted)),
        const SizedBox(height: 16),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          for (final option in _shown) _planCard(option),
          if (!onSale) ...[
            Text(
              'Checkout is not available yet. Prices are in US dollars; your '
              'store shows the final price.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 12),
            ),
            if (c.billingAvailable)
              TextButton(onPressed: _load, child: const Text('Try again')),
          ],
        ],
        const SizedBox(height: 8),
        if (!c.signedIn) ...[
          FilledButton(
            style: primaryButtonStyle(),
            onPressed: () => _account(registering: true),
            child: const Text('Create account to continue'),
          ),
          TextButton(
            onPressed: () => _account(registering: false),
            child: const Text('Already have an account? Sign in'),
          ),
        ] else ...[
          if (plan != null && onSale)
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
            ),
          if (c.billingAvailable)
            TextButton(
              onPressed: buying ? null : _restore,
              child: const Text('Restore purchases'),
            ),
        ],
        const SizedBox(height: 6),
        Text(
          plan == null
              ? 'Subscriptions renew unless canceled in your store.'
              : '${plan.priceString} per ${plan.cycle}'
                    '${plan.trialDays > 0 ? ' after the free trial' : ''}. '
                    'Renews until canceled in your store.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: muted),
        ),
        const SizedBox(height: 16),
        const Text(
          'What Pro adds',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final benefit in proFeatures)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: context.colors.accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(benefit, style: TextStyle(color: muted)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text(
          'Your daily thought, the first chapters of every book, saved and '
          'sharing stay free.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
        const LegalLinks(),
      ],
    );
  }
}
