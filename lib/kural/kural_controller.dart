import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/revenuecat_service.dart';
import 'catalog_store.dart';
import 'quote.dart';
import 'widget_bridge.dart';

class ProAccessRequired implements Exception {}

class MoodCollection {
  const MoodCollection(this.id, this.name, this.mood);
  final String id;
  final String name;
  final String? mood;
}

class KuralController extends ChangeNotifier {
  KuralController({
    CatalogStore? store,
    this.client,
    KuralWidgetBridge? widgetBridge,
  }) : store = store ?? CatalogStore(),
       widgetBridge = widgetBridge ?? KuralWidgetBridge();

  final CatalogStore store;
  final SupabaseClient? client;
  final KuralWidgetBridge widgetBridge;
  final BillingService billing = BillingService();

  List<Quote> _quotes = const [];
  Set<String> _favorites = {};
  List<MoodCollection> _collections = const [];
  WidgetSettings _settings = const WidgetSettings();
  String? _userId;
  String? _fullName;
  bool _isPro = false;
  bool _ready = false;
  String? _message;

  bool get ready => _ready;
  bool get signedIn => _userId != null;
  bool get isPro => _isPro;
  bool get billingAvailable => billing.available;
  String? get fullName => _fullName;
  String? get email => client?.auth.currentUser?.email;
  String? get message => _message;
  WidgetSettings get settings => _settings;
  List<MoodCollection> get collections => _collections;
  Set<String> get favoriteIds => _favorites;
  List<Quote> get allVisible =>
      _quotes.where((quote) => !quote.pro || _isPro).toList();
  String get _owner => _userId ?? 'guest';

  Future<void> initialize({bool background = false}) async {
    await store.open();
    _quotes = await store.allQuotes();
    _settings = WidgetSettings.fromString(
      await store.setting('widget_settings'),
    );
    _userId = client?.auth.currentUser?.id;
    if (!signedIn) {
      _settings = WidgetSettings(language: _settings.language);
    }
    _favorites = await store.favorites(_owner);
    _ready = true;
    notifyListeners();
    await widgetBridge.initialize();
    if (signedIn) {
      await _loadAccount();
      if (!background) unawaited(_connectBilling());
    }
    await publishWidget();
    if (background) {
      await refreshCatalog();
      await publishWidget();
    } else {
      unawaited(refreshCatalog());
    }
  }

  List<Quote> browse({
    String query = '',
    String? category,
    String mood = 'daily',
    bool favoritesOnly = false,
  }) {
    final matches = allVisible.where((quote) {
      if (category != null && quote.category != category) return false;
      if (mood != 'daily' && !quote.emotions.contains(mood)) return false;
      if (favoritesOnly && !_favorites.contains(quote.id)) return false;
      return quote.matches(query, tanglish: _isPro);
    }).toList();
    return query.trim().isEmpty && !favoritesOnly
        ? balancedQuotes(matches, kuralsPerOther: mood == 'daily' ? 2 : 1)
        : matches;
  }

  Quote? quoteFor(String mood) {
    final visible = allVisible;
    final chosenMood = _isPro ? mood : 'daily';
    final candidates = chosenMood == 'daily'
        ? dailyWidgetQuotes(visible)
        : balancedQuotes(
            visible
                .where(
                  (quote) =>
                      quote.widgetFriendly &&
                      quote.emotions.contains(chosenMood),
                )
                .toList(),
            kuralsPerOther: 1,
          ).take(50).toList();
    if (candidates.isEmpty) return null;
    final hours = _isPro && mood == _settings.mood
        ? switch (_settings.refreshRate) {
            'hourly' => 1,
            'three_hour' => 3,
            _ => 24,
          }
        : 24;
    final slot =
        DateTime.now().toUtc().millisecondsSinceEpoch ~/ (hours * 3600000);
    return candidates[slot % candidates.length];
  }

  bool isFavorite(Quote quote) => _favorites.contains(quote.id);

  Future<void> toggleFavorite(Quote quote) async {
    final value = !_favorites.contains(quote.id);
    if (value) {
      _favorites.add(quote.id);
    } else {
      _favorites.remove(quote.id);
    }
    notifyListeners();
    await store.setFavorite(_owner, quote.id, value);
    if (signedIn) unawaited(_flushFavorites());
  }

  Future<void> refreshCatalog() async {
    final db = client;
    if (db == null) return;
    try {
      final config = await db
          .from('app_config')
          .select()
          .eq('id', true)
          .maybeSingle();
      if (config == null) return;
      final version = (config['quotes_version'] as num).toInt();
      final cached =
          int.tryParse(await store.setting('quotes_version') ?? '') ?? 0;
      final proNeedsSync =
          _isPro &&
          await store.setting('pro_synced_for') != '$_userId:$version';
      if (version == cached && config['force_sync'] != true && !proNeedsSync) {
        return;
      }
      final fetched = <Quote>[];
      for (var offset = 0; ; offset += 500) {
        final page = await db
            .from('quotes')
            .select()
            .order('id')
            .range(offset, offset + 499);
        fetched.addAll(page.map((row) => Quote.fromJson(row)));
        if (page.length < 500) break;
      }
      if (fetched.isNotEmpty) {
        await store.saveQuotes(fetched);
        _quotes = await store.allQuotes();
        notifyListeners();
        await publishWidget();
      }
      await store.setSetting('quotes_version', '$version');
      if (_isPro) await store.setSetting('pro_synced_for', '$_userId:$version');
    } catch (error) {
      debugPrint('Quote sync will retry later: $error');
    }
  }

  Future<void> publishWidget() async {
    final active = quoteFor(_settings.mood);
    if (active == null) return;
    try {
      await widgetBridge.publish(
        active: active,
        visibleQuotes: allVisible,
        settings: _settings,
        isPro: _isPro,
      );
    } catch (error) {
      debugPrint('Widget update will retry later: $error');
    }
  }

  Future<void> updateSettings(WidgetSettings settings) async {
    if (!_isPro &&
        (settings.mood != 'daily' ||
            settings.theme != 'glass_dark' ||
            settings.font != 'noto_sans' ||
            settings.refreshRate != 'daily')) {
      throw ProAccessRequired();
    }
    _settings = settings;
    notifyListeners();
    await store.setSetting('widget_settings', jsonEncode(settings.toJson()));
    if (signedIn) {
      unawaited(_syncWidgetSettings());
    }
    await publishWidget();
  }

  Future<void> _syncWidgetSettings() async {
    try {
      await client!.from('widget_preferences').upsert({
        'user_id': _userId,
        'language': _settings.language,
        'theme': _settings.theme,
        'tamil_font': _settings.font,
        'refresh_rate': _settings.refreshRate,
        'mood': _settings.mood,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (error) {
      debugPrint('Widget settings sync will retry later: $error');
    }
  }

  Future<void> _loadAccount() async {
    if (_userId == null || client == null) return;
    try {
      final profile = await client!
          .from('profiles')
          .select()
          .eq('id', _userId!)
          .maybeSingle();
      final expires = DateTime.tryParse('${profile?['pro_expires_at'] ?? ''}');
      _isPro =
          profile?['is_pro'] == true &&
          (expires == null || expires.isAfter(DateTime.now().toUtc()));
      _fullName = profile?['full_name'] as String?;
      final remoteSettings = await client!
          .from('widget_preferences')
          .select()
          .eq('user_id', _userId!)
          .maybeSingle();
      if (remoteSettings != null) {
        _settings = WidgetSettings.fromString(
          jsonEncode({
            'language': remoteSettings['language'],
            'theme': remoteSettings['theme'],
            'font': remoteSettings['tamil_font'],
            'refresh_rate': remoteSettings['refresh_rate'],
            'mood': remoteSettings['mood'],
          }),
        );
        await store.setSetting(
          'widget_settings',
          jsonEncode(_settings.toJson()),
        );
      } else {
        await _syncWidgetSettings();
      }
      if (!_isPro &&
          (_settings.mood != 'daily' ||
              _settings.theme != 'glass_dark' ||
              _settings.font != 'noto_sans' ||
              _settings.refreshRate != 'daily')) {
        _settings = WidgetSettings(language: _settings.language);
      }
      await _syncFavorites();
      if (_isPro) await _loadCollections();
      notifyListeners();
    } catch (error) {
      debugPrint('Account sync will retry later: $error');
    }
  }

  Future<void> _syncFavorites() async {
    final guest = await store.favorites('guest');
    for (final quoteId in guest) {
      await store.setFavorite(_owner, quoteId, true);
    }
    if (guest.isNotEmpty) await store.clearFavorites('guest');
    await _flushFavorites();
    final remote = await client!
        .from('user_favorites')
        .select('quote_id')
        .eq('user_id', _userId!);
    final remoteIds = remote.map((row) => row['quote_id'] as String).toSet();
    final pendingIds = (await store.pendingFavorites(
      _owner,
    )).map((item) => item['quote_id'] as String).toSet();
    final localIds = await store.favorites(_owner);
    for (final quoteId in remoteIds) {
      if (!pendingIds.contains(quoteId) && !localIds.contains(quoteId)) {
        await store.saveRemoteFavorite(_owner, quoteId, true);
      }
    }
    for (final quoteId in localIds.difference(remoteIds)) {
      if (!pendingIds.contains(quoteId)) {
        await store.saveRemoteFavorite(_owner, quoteId, false);
      }
    }
    _favorites = await store.favorites(_owner);
  }

  Future<void> _flushFavorites() async {
    if (!signedIn || client == null) return;
    for (final item in await store.pendingFavorites(_owner)) {
      final quoteId = item['quote_id'] as String;
      try {
        if (item['desired'] == 1) {
          await client!.from('user_favorites').upsert({
            'user_id': _userId,
            'quote_id': quoteId,
          });
        } else {
          await client!
              .from('user_favorites')
              .delete()
              .eq('user_id', _userId!)
              .eq('quote_id', quoteId);
        }
        await store.clearPendingFavorite(_owner, quoteId);
      } catch (error) {
        debugPrint('Favorite sync will retry later: $error');
      }
    }
  }

  Future<void> _loadCollections() async {
    final rows = await client!
        .from('user_collections')
        .select()
        .eq('user_id', _userId!)
        .order('created_at');
    _collections = [
      for (final row in rows)
        MoodCollection(
          row['id'] as String,
          row['name'] as String,
          row['mood'] as String?,
        ),
    ];
  }

  Future<void> createCollection(String name, {String? mood}) async {
    if (!_isPro) throw ProAccessRequired();
    await client!.from('user_collections').insert({
      'user_id': _userId,
      'name': name.trim(),
      'mood': mood,
    });
    await _loadCollections();
    notifyListeners();
  }

  Future<void> addToCollection(String collectionId, Quote quote) async {
    if (!_isPro) throw ProAccessRequired();
    await client!.from('collection_quotes').upsert({
      'collection_id': collectionId,
      'user_id': _userId,
      'quote_id': quote.id,
    });
  }

  Future<void> sendRegistrationCode(String email) async {
    if (client == null) throw StateError('Account service is unavailable.');
    await client!.functions.invoke('send-otp', body: {'email': email.trim()});
  }

  Future<void> register({
    required String email,
    required String code,
    required String password,
    required String fullName,
  }) async {
    if (client == null) throw StateError('Account service is unavailable.');
    await client!.functions.invoke(
      'verify-and-register',
      body: {
        'email': email.trim(),
        'otp': code.trim(),
        'password': password,
        'full_name': fullName.trim(),
      },
    );
    await signIn(email, password);
  }

  Future<void> signIn(String email, String password) async {
    if (client == null) throw StateError('Account service is unavailable.');
    await client!.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    _userId = client!.auth.currentUser?.id;
    _favorites = await store.favorites(_owner);
    await _loadAccount();
    unawaited(_connectBilling());
    unawaited(refreshCatalog());
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) async =>
      client!.auth.resetPasswordForEmail(email.trim());

  Future<void> finishPasswordReset(
    String email,
    String code,
    String password,
  ) async {
    if (client == null) throw StateError('Account service is unavailable.');
    if (password.length < 8) throw ArgumentError('Use at least 8 characters.');
    final result = await client!.auth.verifyOTP(
      type: OtpType.recovery,
      email: email.trim(),
      token: code.trim(),
    );
    if (result.session == null) {
      throw StateError('The reset code is invalid or expired.');
    }
    await client!.auth.updateUser(UserAttributes(password: password));
    _userId = client!.auth.currentUser?.id;
    _favorites = await store.favorites(_owner);
    await _loadAccount();
    notifyListeners();
  }

  Future<void> _connectBilling() async {
    if (!billing.available || _userId == null) return;
    try {
      await billing.logIn(_userId!, (_) => unawaited(refreshAccount()));
    } catch (error) {
      debugPrint('Billing connection will retry later: $error');
    }
  }

  Future<void> refreshAccount() async {
    await _loadAccount();
    await refreshCatalog();
    await publishWidget();
  }

  Future<List<PlanOption>> plans() => billing.plans();

  Future<String?> subscriptionManagementUrl() async {
    if (_userId == null) return null;
    return billing.managementUrl(_userId!);
  }

  Future<bool> purchase(PlanOption plan) async {
    if (!signedIn) throw StateError('Sign in before subscribing.');
    final purchased = await billing.purchase(plan);
    if (purchased) await refreshAccount();
    return purchased;
  }

  Future<bool> restorePurchases() async {
    final restored = await billing.restore();
    if (restored) await refreshAccount();
    return restored;
  }

  Future<void> signOut() async {
    final previous = _userId;
    try {
      await billing.logOut();
    } catch (_) {}
    await client?.auth.signOut();
    if (previous != null) await store.clearFavorites(previous);
    await store.removeProQuotes();
    await store.setSetting('pro_synced_for', '');
    _quotes = await store.allQuotes();
    _userId = null;
    _fullName = null;
    _isPro = false;
    _collections = const [];
    _favorites = await store.favorites('guest');
    _settings = const WidgetSettings();
    await store.setSetting('widget_settings', jsonEncode(_settings.toJson()));
    notifyListeners();
    await publishWidget();
  }

  Future<void> deleteAccount() async {
    if (!signedIn) return;
    await client!.functions.invoke('delete-account', body: const {});
    await signOut();
  }

  void showMessage(String? message) {
    _message = message;
    notifyListeners();
  }
}
