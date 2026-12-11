import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../core/config/env.dart';

/// In the order the Pro sheet lists them.
enum PlanKind { monthly, quarter, annual }

class PlanOption {
  const PlanOption({
    required this.kind,
    required this.priceString,
    required this.price,
    this.trialDays = 0,
    this.perMonth,
    this.package,
  });

  final PlanKind kind;
  final String priceString;
  final double price;
  final int trialDays;

  /// A longer plan's price worked out for one month, as the store writes it.
  final String? perMonth;
  final Package? package;

  String get title => switch (kind) {
    PlanKind.monthly => 'Monthly',
    PlanKind.quarter => 'Quarterly',
    PlanKind.annual => 'Yearly',
  };

  /// How and when the amount is charged.
  String get summary {
    final billed = 'billed every $cycle';
    if (trialDays > 0) return '$trialDays days free, then $billed';
    if (kind != PlanKind.monthly && perMonth != null) {
      return '$perMonth a month, $billed';
    }
    return 'Billed every $cycle';
  }

  /// For the renewal terms sentence.
  String get cycle => switch (kind) {
    PlanKind.monthly => 'month',
    PlanKind.annual => 'year',
    PlanKind.quarter => '3 months',
  };
}

/// Google Play Billing / StoreKit through RevenueCat.
class BillingService {
  bool _configured = false;

  /// Always the current account's callback.
  void Function(bool isPro)? _onChange;

  bool get available => Env.revenueCatKey.isNotEmpty;

  Future<String?> managementUrl([String? userId]) async {
    if (!available) return null;
    if (!_configured) {
      if (userId == null) return null;
      await _configure(userId);
    } else if (userId != null) {
      await Purchases.logIn(userId);
    }
    return (await Purchases.getCustomerInfo()).managementURL;
  }

  Future<void> logIn(String userId, void Function(bool isPro) onChange) async {
    if (!available) return;
    _onChange = onChange;
    if (!_configured) {
      await _configure(userId);
    } else {
      await Purchases.logIn(userId);
    }
    onChange(_isPro(await Purchases.getCustomerInfo()));
  }

  /// Without a [userId] the store is anonymous, which is enough to read prices.
  Future<void> _configure([String? userId]) async {
    await Purchases.configure(
      PurchasesConfiguration(Env.revenueCatKey)..appUserID = userId,
    );
    Purchases.addCustomerInfoUpdateListener((i) => _onChange?.call(_isPro(i)));
    _configured = true;
  }

  Future<void> logOut() async {
    if (_configured && !await Purchases.isAnonymous) await Purchases.logOut();
  }

  bool _isPro(CustomerInfo info) =>
      info.entitlements.active.containsKey(AppConfig.proEntitlement);

  /// Prices are readable before signing in.
  Future<List<PlanOption>> plans() async {
    if (!available) return const [];
    if (!_configured) await _configure();
    final current = (await Purchases.getOfferings()).current;
    if (current == null) return const [];
    final plans = <PlanOption>[];
    for (final p in current.availablePackages) {
      final kind = switch (p.packageType) {
        PackageType.monthly => PlanKind.monthly,
        PackageType.annual => PlanKind.annual,
        PackageType.threeMonth => PlanKind.quarter,
        _ => null,
      };
      if (kind == null) continue;
      final product = p.storeProduct;
      plans.add(
        PlanOption(
          kind: kind,
          priceString: product.priceString,
          price: product.price,
          trialDays: _trialDays(product),
          perMonth: product.pricePerMonthString,
          package: p,
        ),
      );
    }
    plans.sort((a, b) => a.kind.index.compareTo(b.kind.index));
    return plans;
  }

  /// Only advertise a trial the store will actually grant this user.
  int _trialDays(StoreProduct product) {
    final period = product.defaultOption?.freePhase?.billingPeriod;
    if (period == null) return 0;
    return switch (period.unit) {
      PeriodUnit.day => period.value,
      PeriodUnit.week => period.value * 7,
      PeriodUnit.month => period.value * 30,
      _ => 0,
    };
  }

  /// Returns true when the purchase left the user with Pro, false if the user
  /// backed out.
  Future<bool> purchase(PlanOption plan) async {
    try {
      final result = await Purchases.purchase(
        PurchaseParams.package(plan.package!),
      );
      return _isPro(result.customerInfo);
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) ==
          PurchasesErrorCode.purchaseCancelledError) {
        return false;
      }
      rethrow;
    }
  }

  Future<bool> restore() async {
    if (!_configured) return false;
    return _isPro(await Purchases.restorePurchases());
  }
}
