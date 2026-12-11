import 'package:flutter/material.dart';

import '../services/revenuecat_service.dart';
import 'account_sheet.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'sheets.dart';

void showPro(BuildContext context, KuralController controller) =>
    showSheet<void>(context, _ProContent(controller: controller));

class _ProContent extends StatefulWidget {
  const _ProContent({required this.controller});
  final KuralController controller;
  @override
  State<_ProContent> createState() => _ProContentState();
}

class _ProContentState extends State<_ProContent> {
  static const _benefits = [
    'Quotes for how you feel: sad, focus, calm, anxious, angry',
    'Your own collections',
    'Mood buttons on the home screen widget',
    '8 widget designs, more fonts and share styles',
    'A new widget thought hourly or every 3 hours',
  ];

  bool loading = true;
  bool buying = false;
  List<PlanOption> plans = [];
  PlanKind? chosen;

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
    } catch (error) {
      debugPrint('Plans could not be loaded: $error');
    }
    if (!mounted) return;
    setState(() {
      loading = false;
      chosen ??= plans.any((p) => p.kind == PlanKind.annual)
          ? PlanKind.annual
          : plans.firstOrNull?.kind;
    });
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
    final plan = plans.where((p) => p.kind == chosen).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SectionTitle('Make every word yours'),
        const SizedBox(height: 14),
        for (final benefit in _benefits)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: KuralColors.accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    benefit,
                    style: const TextStyle(color: KuralColors.muted),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (plans.isEmpty) ...[
          const Text(
            'Plans are not available on this device yet.',
            style: TextStyle(color: KuralColors.muted),
          ),
          if (c.billingAvailable)
            TextButton(onPressed: _load, child: const Text('Try again')),
        ] else
          for (final option in plans)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: option.kind == chosen
                        ? KuralColors.accent
                        : KuralColors.line,
                  ),
                ),
                child: ListTile(
                  selected: option.kind == chosen,
                  leading: Icon(
                    option.kind == chosen
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                  ),
                  title: Text(option.title),
                  subtitle: Text(option.summary),
                  trailing: Text(
                    '${option.priceString}\nper ${option.cycle}',
                    textAlign: TextAlign.end,
                  ),
                  onTap: () => setState(() => chosen = option.kind),
                ),
              ),
            ),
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
          if (plan != null)
            FilledButton(
              style: primaryButtonStyle(),
              onPressed: buying ? null : () => _buy(plan),
              child: Text(
                buying
                    ? 'Please wait…'
                    : plan.trialDays > 0
                    ? 'Start ${plan.trialDays} days free'
                    : 'Continue with ${plan.title}',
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
          style: const TextStyle(fontSize: 11, color: KuralColors.muted),
        ),
        const LegalLinks(),
      ],
    );
  }
}
