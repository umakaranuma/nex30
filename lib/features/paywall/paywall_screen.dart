import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../domain/vision.dart';
import '../../services/revenuecat_service.dart';
import '../../state/app_controller.dart';

/// The planned prices, shown while no store is connected: demo mode, or a
/// development build without the RevenueCat key. Real prices come from the
/// store.
const _previewPlans = [
  PlanOption(
    kind: PlanKind.annual,
    priceString: r'$29.99',
    price: 29.99,
    trialDays: 7,
  ),
  PlanOption(kind: PlanKind.quarter, priceString: r'$12.99', price: 12.99),
  PlanOption(kind: PlanKind.monthly, priceString: r'$4.99', price: 4.99),
];

/// Best value first.
const _order = [PlanKind.annual, PlanKind.quarter, PlanKind.monthly];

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

  bool get _preview =>
      Env.isDemo || (!kReleaseMode && !ref.read(billingProvider).available);

  Future<void> _load() async {
    setState(() => _plans = null);
    List<PlanOption> plans;
    try {
      plans = _preview
          ? _previewPlans
          : await ref.read(billingProvider).plans();
    } catch (e) {
      debugPrint('Offerings unavailable: $e');
      plans = const [];
    }
    plans = [
      ...plans,
    ]..sort((a, b) => _order.indexOf(a.kind).compareTo(_order.indexOf(b.kind)));
    if (mounted) setState(() => _plans = plans);
  }

  /// A subscription belongs to an account, so it follows the user.
  void _signIn({required bool create}) =>
      context.push('${create ? '/register' : '/login'}?next=paywall');

  Future<void> _buy(PlanOption plan) async {
    if (!ref.read(appProvider).signedIn) return _signIn(create: false);
    if (plan.package == null && !Env.isDemo) {
      showMessage(
        context,
        'Buying is not switched on yet. Add the RevenueCat key to env.json.',
      );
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
    if (!ref.read(appProvider).signedIn) {
      showMessage(context, 'Log in to restore your purchase.');
      return _signIn(create: false);
    }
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
    final signedIn = ref.watch(appProvider.select((d) => d.signedIn));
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
                  if (!isPro && !signedIn) ...[
                    Text(
                      plan != null && plan.trialDays > 0
                          ? 'Create an account or log in to start your '
                                '${plan.trialDays}-day free trial.'
                          : 'Create an account or log in to subscribe. Pro '
                                'stays with your account.',
                      textAlign: TextAlign.center,
                      style: context.texts.bodySmall,
                    ),
                    const SizedBox(height: Gap.s),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: () => _signIn(create: false),
                            child: const Text('Log in'),
                          ),
                        ),
                        const SizedBox(width: Gap.s),
                        Expanded(
                          flex: 3,
                          child: PrimaryButton(
                            label: 'Create account',
                            onPressed: () => _signIn(create: true),
                          ),
                        ),
                      ],
                    ),
                  ] else if (!isPro && plan != null) ...[
                    PrimaryButton(
                      label: plan.trialDays > 0
                          ? 'Start ${plan.trialDays}-Day Free Trial'
                          : 'Subscribe',
                      busy: _busy,
                      onPressed: () => _buy(plan),
                    ),
                    const SizedBox(height: Gap.xs),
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
            padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(Gap.control),
                    ),
                    child: Icon(Icons.workspace_premium, color: c.primary),
                  ),
                  const SizedBox(width: Gap.card),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${AppConfig.appName.toUpperCase()} PRO',
                          style: context.texts.titleLarge,
                        ),
                        Text(
                          'More resolutions and more planning help.',
                          style: context.texts.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (isPro) ...[
                const SizedBox(height: Gap.m),
                const AppCard(child: Text('You already have Pro. Thank you!')),
              ] else ...[
                const SectionTitle('Choose your plan'),
                if (plans == null)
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
                      padding: const EdgeInsets.only(bottom: Gap.s),
                      child: _PlanCard(
                        plan: p,
                        selected: p == plan,
                        saving: p.kind == PlanKind.annual ? _saving(plans) : 0,
                        onTap: () => setState(() => _selected = p.kind),
                      ),
                    ),
                  if (_preview)
                    Text(
                      'Preview prices. Real prices come from the app store.',
                      textAlign: TextAlign.center,
                      style: context.texts.bodySmall,
                    ),
                ],
              ],
              const SectionTitle('Free and Pro'),
              const _Comparison(),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.saving,
    required this.onTap,
  });

  final PlanOption plan;
  final bool selected;
  final int saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: AppCard(
        borderColor: selected ? c.primary : null,
        padding: const EdgeInsets.all(Gap.card),
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? c.primary : c.textMuted,
              size: 22,
            ),
            const SizedBox(width: Gap.card),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: Gap.s,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(plan.title, style: context.texts.titleSmall),
                      if (saving > 0) Pill('Save $saving%', color: c.primary),
                    ],
                  ),
                  Text(plan.summary, style: context.texts.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: Gap.s),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(plan.priceString, style: context.texts.titleMedium),
                Text('per ${plan.cycle}', style: context.texts.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What each plan includes. The numbers are the limits the app enforces.
class _Comparison extends StatelessWidget {
  const _Comparison();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget cell(String value, {bool pro = false}) => SizedBox(
      width: 68,
      child: switch (value) {
        'yes' => Icon(
          Icons.check_circle,
          size: 18,
          color: c.primary,
          semanticLabel: 'Included',
        ),
        'no' => Icon(
          Icons.remove,
          size: 18,
          color: c.textMuted,
          semanticLabel: 'Not included',
        ),
        _ => Text(
          value,
          textAlign: TextAlign.center,
          style: pro
              ? context.texts.labelMedium?.copyWith(color: c.primary)
              : context.texts.bodySmall,
        ),
      },
    );

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: Gap.card,
        vertical: Gap.s,
      ),
      child: Column(
        children: [
          Row(children: [const Spacer(), cell('Free'), cell('Pro', pro: true)]),
          for (final (icon, feature, free, pro) in const [
            (
              Icons.flag_outlined,
              'Active resolutions',
              '${AppConfig.freeActiveGoals}',
              'No limit',
            ),
            (
              Icons.auto_awesome_outlined,
              'AI plans and reviews',
              '${AppConfig.freeAiTrial} tries',
              '${AppConfig.proAiMonthly} a month',
            ),
            (
              Icons.insights_outlined,
              'Progress history',
              '${AppConfig.freeHistoryWeeks} weeks',
              '${AppConfig.proHistoryWeeks} weeks',
            ),
            (
              Icons.replay,
              'Recover a missed day',
              '${AppConfig.freeRecoveries} a month',
              'Any time',
            ),
            (
              Icons.photo_outlined,
              'Your photos on vision cards',
              '$freePhotoCards card',
              'All cards',
            ),
            (Icons.ios_share, 'Share your vision board', 'no', 'yes'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.s),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: c.textMuted),
                  const SizedBox(width: Gap.s),
                  Expanded(child: Text(feature)),
                  cell(free),
                  cell(pro, pro: true),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
