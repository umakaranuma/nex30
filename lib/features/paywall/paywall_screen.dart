import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../services/revenuecat_service.dart';
import '../../state/app_controller.dart';

/// Shown only in demo mode; real prices always come from the store.
const _demoPlans = [
  PlanOption(kind: PlanKind.monthly, priceString: r'$4.99', price: 4.99),
  PlanOption(
    kind: PlanKind.annual,
    priceString: r'$29.99',
    price: 29.99,
    trialDays: 7,
  ),
  PlanOption(kind: PlanKind.quarter, priceString: r'$12.99', price: 12.99),
];

class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key});

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  List<PlanOption>? _plans;
  PlanKind _selected = PlanKind.annual;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _plans = null);
    List<PlanOption> plans;
    try {
      plans = Env.isDemo ? _demoPlans : await ref.read(billingProvider).plans();
    } catch (e) {
      debugPrint('Offerings unavailable: $e');
      plans = const [];
    }
    if (mounted) setState(() => _plans = plans);
  }

  Future<void> _buy(PlanOption plan) async {
    // A subscription is tied to an account so it follows the user.
    if (!ref.read(appProvider).signedIn) {
      context.push('/login?next=paywall');
      return;
    }
    setState(() => _busy = true);
    try {
      final ok = await ref.read(appProvider.notifier).purchase(plan);
      if (ok && mounted) {
        showMessage(context, 'Welcome to Pro!');
        context.pop();
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      final ok = await ref.read(appProvider.notifier).restorePurchases();
      if (mounted) {
        showMessage(
          context,
          ok ? 'Pro restored.' : 'No active subscription found.',
        );
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Save 50%" computed from live prices, never hard-coded.
  int _saving(List<PlanOption> plans) {
    final monthly = plans.where((p) => p.kind == PlanKind.monthly).firstOrNull;
    final annual = plans.where((p) => p.kind == PlanKind.annual).firstOrNull;
    if (monthly == null || annual == null || monthly.price <= 0) return 0;
    return ((1 - annual.price / (monthly.price * 12)) * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isPro = ref.watch(appProvider.select((d) => d.isPro));
    final plans = _plans;
    final plan = plans == null || plans.isEmpty
        ? null
        : plans.firstWhere(
            (p) => p.kind == _selected,
            orElse: () => plans.first,
          );
    return Scaffold(
      appBar: AppBar(leading: const CloseButton()),
      // Pinned, so the price terms and button are visible on any screen size.
      bottomNavigationBar: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Gap.pageWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.xs),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!Env.isDemo &&
                      !isPro &&
                      !ref.watch(appProvider.select((d) => d.signedIn)))
                    PrimaryButton(
                      label: 'Create an account to subscribe',
                      onPressed: () => context.push('/register?next=paywall'),
                    )
                  else if (!isPro && plan != null) ...[
                    PrimaryButton(
                      label: plan.trialDays > 0
                          ? 'Start ${plan.trialDays}-Day Free Trial'
                          : 'Subscribe',
                      busy: _busy,
                      onPressed: () => _buy(plan),
                    ),
                    const SizedBox(height: Gap.s),
                    Text(
                      '${plan.trialDays > 0 ? 'Free for ${plan.trialDays} days, then ' : ''}'
                      '${plan.priceString} per ${plan.cycle}. Renews automatically '
                      'until cancelled in your store account.',
                      textAlign: TextAlign.center,
                      style: context.texts.bodySmall,
                    ),
                  ],
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: _busy ? null : _restore,
                        child: const Text('Restore Purchases'),
                      ),
                      if (Env.termsUrl.isNotEmpty)
                        TextButton(
                          onPressed: () => launchUrl(Uri.parse(Env.termsUrl)),
                          child: const Text('Terms'),
                        ),
                      if (Env.privacyUrl.isNotEmpty)
                        TextButton(
                          onPressed: () => launchUrl(Uri.parse(Env.privacyUrl)),
                          child: const Text('Privacy'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: PageWidth(
          child: ListView(
            padding: const EdgeInsets.all(Gap.m),
            children: [
              Container(
                padding: const EdgeInsets.all(Gap.m),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Gap.radius),
                  border: Border.all(color: c.border),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      c.accent.withValues(alpha: 0.22),
                      const Color(0xFF8B5CF6).withValues(alpha: 0.10),
                      c.card,
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    Icon(Icons.workspace_premium, size: 40, color: c.accent),
                    const SizedBox(height: Gap.s),
                    Text(
                      '${AppConfig.appName.toUpperCase()} PRO',
                      style: context.texts.headlineSmall?.copyWith(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: Gap.s),
                    Text(
                      'More resolutions and more planning help. Everything you '
                      'already use stays free.',
                      textAlign: TextAlign.center,
                      style: context.texts.bodySmall,
                    ),
                    const SizedBox(height: Gap.m),
                    for (final feature in const [
                      'Unlimited active resolutions',
                      '${AppConfig.proAiMonthly} AI requests a month: plans, '
                          'easier steps and weekly reviews',
                      '12 weeks of progress history',
                      'Your own photos on every vision card, and a shareable '
                          'board',
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Icon(Icons.check, size: 18, color: c.primary),
                            const SizedBox(width: Gap.s),
                            Expanded(child: Text(feature)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.m),
              if (isPro)
                const AppCard(child: Text('You already have Pro. Thank you!'))
              else if (plans == null)
                const Center(child: CircularProgressIndicator())
              else if (plan == null)
                AppCard(
                  onTap: _load,
                  child: const Text(
                    'Plans are unavailable right now. Tap to try again.',
                  ),
                )
              else ...[
                for (final p in plans)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.card),
                    child: Semantics(
                      selected: p == plan,
                      button: true,
                      child: AppCard(
                        borderColor: p == plan ? c.primary : null,
                        onTap: () => setState(() => _selected = p.kind),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.title, style: context.texts.bodySmall),
                                  Text.rich(
                                    TextSpan(
                                      text: p.priceString,
                                      style: context.texts.titleLarge,
                                      children: [
                                        TextSpan(
                                          text: ' / ${p.period}',
                                          style: context.texts.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (p.kind == PlanKind.annual && _saving(plans) > 0)
                              Pill('Save ${_saving(plans)}%', color: c.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
