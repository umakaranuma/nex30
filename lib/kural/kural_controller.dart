import 'dart:async';
import 'dart:math';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/revenuecat_service.dart';
import 'books.dart';
import 'catalog_store.dart';
import 'lock_screen.dart';
import 'quote.dart';
import 'widget_bridge.dart';

class ProAccessRequired implements Exception {}

class MoodCollection {
  const MoodCollection(
    this.id,
    this.name,
    this.mood, {
    this.quoteIds = const [],
  });
  final String id;
  final String name;
  final String? mood;

  /// Oldest first.
  final List<String> quoteIds;
}

class KuralController extends ChangeNotifier {
  KuralController({
    CatalogStore? store,
    this.client,
    KuralWidgetBridge? widgetBridge,
    LockScreen? lockScreen,
  }) : store = store ?? CatalogStore(),
       widgetBridge = widgetBridge ?? KuralWidgetBridge(),
       lockScreen = lockScreen ?? LockScreen();

  final CatalogStore store;
  final SupabaseClient? client;
  final KuralWidgetBridge widgetBridge;
  final LockScreen lockScreen;
  final BillingService billing = BillingService();

  List<Quote> _quotes = const [];
  Set<String> _favorites = {};
  List<MoodCollection> _collections = const [];
  WidgetSettings _settings = const WidgetSettings();
  String? _userId;
  String? _fullName;
  bool _isPro = false;
  bool _ready = false;
  int _skips = 0;

  bool get ready => _ready;
  bool get signedIn => _userId != null;
  bool get isPro => _isPro;
  bool get billingAvailable => billing.available;
  bool get accountsAvailable => client != null;
  String? get fullName => _fullName;
  String? get email => client?.auth.currentUser?.email;
  WidgetSettings get settings => _settings;
  String _seed = '';
  ThemeMode _themeMode = ThemeMode.system;

  /// Light, dark, or whichever the phone is set to.
  ThemeMode get themeMode => _themeMode;

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await store.setSetting('theme_mode', mode.name);
    await publishWidget();
  }

  List<MoodCollection> get collections => _collections;
  Set<String> get favoriteIds => _favorites;
  List<Quote> get allVisible =>
      _quotes.where((quote) => !quote.pro || _isPro).toList();
  String get _owner => _userId ?? 'guest';

  /// Made once on each phone, so that two readers do not get the same thought.
  Future<String> _rotationSeed() async {
    final saved = await store.setting('rotation_seed');
    if (saved != null) return saved;
    final seed = '${Random().nextInt(0x7fffffff)}';
    await store.setSetting('rotation_seed', seed);
    return seed;
  }

  /// Pro reads everything; free readers the start of each book.
  bool canRead(Quote quote) => isPro || freeToRead(quote);

  /// How many matches of a search a free reader would get with Pro.
  int lockedMatches({String query = '', String? category}) => isPro
      ? 0
      : allVisible
            .where(
              (q) =>
                  !freeToRead(q) &&
                  (category == null || q.category == category) &&
                  q.matches(query, tanglish: false),
            )
            .length;

  Future<void> initialize({bool background = false}) async {
    await store.open();
    _quotes = await store.allQuotes();
    _seed = await _rotationSeed();
    final theme = await store.setting('theme_mode');
    _themeMode = ThemeMode.values.asNameMap()[theme] ?? ThemeMode.system;
    _settings = WidgetSettings.fromString(
      await store.setting('widget_settings'),
    );
    _userId = client?.auth.currentUser?.id;
    if (!signedIn) {
      _settings = WidgetSettings(language: _settings.language);
    } else {
      _isPro = await _rememberedPro();
    }
    _favorites = await store.favorites(_owner);
    _ready = true;
    notifyListeners();
    await widgetBridge.initialize();
    if (signedIn) {
      await _loadAccount();
      if (!background) unawaited(_connectBilling());
    }
    await adoptNativeChoices();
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
      // What a reader saved from a daily thought stays theirs to see.
      if (!favoritesOnly && !canRead(quote)) return false;
      if (category != null && quote.category != category) return false;
      if (mood != 'daily' && !quote.emotions.contains(mood)) return false;
      if (favoritesOnly && !_favorites.contains(quote.id)) return false;
      return quote.matches(query, tanglish: _isPro);
    }).toList();
    return query.trim().isEmpty && !favoritesOnly
        ? balancedQuotes(matches, kuralsPerOther: mood == 'daily' ? 2 : 1)
        : matches;
  }

  /// Free readers get one thought a day. Pro readers choose a mood, how often
  /// it changes, and can ask for another at any time.
  Quote? quoteFor(String mood) {
    final candidates = widgetPool(
      allVisible,
      isPro ? mood : 'daily',
      seed: _seed,
    );
    if (candidates.isEmpty) return null;
    final hours = isPro && mood == _settings.mood
        ? switch (_settings.refreshRate) {
            'hourly' => 1,
            'three_hour' => 3,
            _ => 24,
          }
        : 24;
    final slot = thoughtSlot(DateTime.now(), hours) + (isPro ? _skips : 0);
    return candidates[slot % candidates.length];
  }

  Future<void> showAnother() async {
    if (!isPro) throw ProAccessRequired();
    _skips++;
    notifyListeners();
    await widgetBridge.saveSkips(_skips);
    await publishWidget();
  }

  /// Picks up what was tapped on the widget or lock screen, so that publishing
  /// from the app does not undo it.
  Future<void> adoptNativeChoices() async {
    try {
      _skips = await widgetBridge.skips() ?? _skips;
      final mood = await widgetBridge.takeChosenMood();
      if (mood != null && isPro && mood != _settings.mood) {
        await updateSettings(_settings.copyWith(mood: mood));
      } else {
        // Also redraws "today's thought" when the app is reopened a day later.
        notifyListeners();
      }
    } catch (error) {
      debugPrint('Widget choices will be read later: $error');
    }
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
        seed: _seed,
        appearance: _themeMode.name,
        settings: _settings,
        isPro: isPro,
      );
    } catch (error) {
      debugPrint('Widget update will retry later: $error');
    }
    try {
      await lockScreen.refresh();
    } catch (error) {
      // The background isolate has no activity; the native alarm covers it.
      debugPrint('Lock screen update will retry later: $error');
    }
  }

  Future<void> updateSettings(WidgetSettings settings) async {
    if (!isPro &&
        (settings.mood != 'daily' ||
            settings.theme != 'glass_dark' ||
            settings.font != 'noto_sans' ||
            settings.refreshRate != 'daily')) {
      throw ProAccessRequired();
    }
    _settings = settings;
    notifyListeners();
    await store.setSetting('widget_settings', jsonEncode(settings.toJson()));
    // A choice made here replaces one tapped natively and not yet picked up.
    await widgetBridge.takeChosenMood();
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
      _fullName =
          profile?['full_name'] as String? ??
          client!.auth.currentUser?.userMetadata?['full_name'] as String?;
      await _rememberPro(expires);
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
      if (_isPro) {
        await _loadCollections();
      } else {
        _collections = const [];
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Account sync will retry later: $error');
    }
  }

  /// So that Pro, and the Pro widget design, survive a start without internet.
  /// The server still checks every request that needs Pro.
  Future<void> _rememberPro(DateTime? expires) => store.setSetting(
    'pro_account',
    _isPro ? '$_userId|${expires?.toIso8601String() ?? ''}' : '',
  );

  Future<bool> _rememberedPro() async {
    final parts = (await store.setting('pro_account') ?? '').split('|');
    if (parts.length != 2 || parts.first != _userId) return false;
    final expires = DateTime.tryParse(parts.last);
    return expires == null || expires.isAfter(DateTime.now().toUtc());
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
    final contents = <String, List<String>>{};
    for (var offset = 0; ; offset += 500) {
      final page = await client!
          .from('collection_quotes')
          .select('collection_id, quote_id')
          .eq('user_id', _userId!)
          .order('added_at')
          .order('quote_id')
          .range(offset, offset + 499);
      for (final row in page) {
        contents
            .putIfAbsent(row['collection_id'] as String, () => [])
            .add(row['quote_id'] as String);
      }
      if (page.length < 500) break;
    }
    _collections = [
      for (final row in rows)
        MoodCollection(
          row['id'] as String,
          row['name'] as String,
          row['mood'] as String?,
          quoteIds: contents[row['id']] ?? const [],
        ),
    ];
  }

  Future<void> _reloadCollections() async {
    await _loadCollections();
    notifyListeners();
  }

  /// Quotes in a collection that this device can show, in the order added.
  List<Quote> quotesIn(MoodCollection collection) {
    final byId = {for (final quote in allVisible) quote.id: quote};
    return [for (final id in collection.quoteIds) ?byId[id]];
  }

  /// Returns the new collection's id.
  Future<String> createCollection(String name, {String? mood}) async {
    if (!isPro) throw ProAccessRequired();
    final row = await client!
        .from('user_collections')
        .insert({'user_id': _userId, 'name': name.trim(), 'mood': mood})
        .select('id')
        .single();
    await _reloadCollections();
    return row['id'] as String;
  }

  Future<void> renameCollection(String collectionId, String name) async {
    if (!isPro) throw ProAccessRequired();
    await client!
        .from('user_collections')
        .update({'name': name.trim()})
        .eq('id', collectionId);
    await _reloadCollections();
  }

  Future<void> deleteCollection(String collectionId) async {
    if (!isPro) throw ProAccessRequired();
    await client!.from('user_collections').delete().eq('id', collectionId);
    await _reloadCollections();
  }

  Future<void> addToCollection(String collectionId, Quote quote) async {
    if (!isPro) throw ProAccessRequired();
    await client!.from('collection_quotes').upsert({
      'collection_id': collectionId,
      'user_id': _userId,
      'quote_id': quote.id,
    });
    await _reloadCollections();
  }

  Future<void> removeFromCollection(String collectionId, Quote quote) async {
    if (!isPro) throw ProAccessRequired();
    await client!
        .from('collection_quotes')
        .delete()
        .eq('collection_id', collectionId)
        .eq('quote_id', quote.id);
    await _reloadCollections();
  }

  /// Supabase Auth emails the code itself, through the project's SMTP settings.
  Future<void> sendRegistrationCode(String email) async {
    if (client == null) throw StateError('Account service is unavailable.');
    await client!.auth.signInWithOtp(email: email.trim());
  }

  Future<void> register({
    required String email,
    required String code,
    required String password,
    required String fullName,
  }) async {
    if (client == null) throw StateError('Account service is unavailable.');
    final auth = client!.auth;
    // A code works once. If saving the password failed last time, the email is
    // already proven and only the password still has to be set.
    if (auth.currentUser?.email?.toLowerCase() != email.trim().toLowerCase()) {
      final result = await auth.verifyOTP(
        type: OtpType.email,
        email: email.trim(),
        token: code.trim(),
      );
      if (result.session == null) {
        throw StateError('That code is wrong or has expired.');
      }
    }
    final name = {'full_name': fullName.trim()};
    try {
      await auth.updateUser(UserAttributes(password: password, data: name));
    } on AuthException catch (error) {
      // An address that had an account, given the password it already has.
      if (error.code != 'same_password') rethrow;
      await auth.updateUser(UserAttributes(data: name));
    }
    await _openSession();
  }

  Future<void> signIn(String email, String password) async {
    if (client == null) throw StateError('Account service is unavailable.');
    await client!.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    await _openSession();
  }

  Future<void> _openSession() async {
    _userId = client!.auth.currentUser?.id;
    _favorites = await store.favorites(_owner);
    await _loadAccount();
    unawaited(_connectBilling());
    unawaited(refreshCatalog());
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) async {
    if (client == null) throw StateError('Account service is unavailable.');
    await client!.auth.resetPasswordForEmail(email.trim());
  }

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
    unawaited(_connectBilling());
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
    if (purchased) {
      await refreshAccount();
      // Pro is granted by the store webhook, which can lag the payment.
      for (var attempt = 0; attempt < 4 && !_isPro; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        await refreshAccount();
      }
    }
    return purchased;
  }

  Future<bool> restorePurchases() async {
    if (!billing.available) {
      throw StateError('Purchases are not available on this device yet.');
    }
    await _connectBilling();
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
    await store.setSetting('pro_account', '');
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
}
