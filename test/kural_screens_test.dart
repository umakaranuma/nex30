import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/kural/catalog_store.dart';
import 'package:nex30/kural/errors.dart';
import 'package:nex30/kural/kural_app.dart';
import 'package:nex30/kural/kural_controller.dart';
import 'package:nex30/kural/kural_theme.dart';
import 'package:nex30/kural/lock_screen.dart';
import 'package:nex30/kural/quote.dart';
import 'package:nex30/kural/widget_designs.dart';
import 'package:nex30/kural/plan_card.dart';
import 'package:nex30/kural/widget_bridge.dart';
import 'package:nex30/kural/pro_sheet.dart';
import 'package:nex30/services/revenuecat_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The real catalog, held in memory instead of SQLite.
class _MemoryStore implements CatalogStore {
  _MemoryStore(this.quotes);
  final List<Quote> quotes;
  final _favorites = <String, Set<String>>{};
  final _settings = <String, String>{};

  @override
  Future<void> open() async {}
  @override
  Future<List<Quote>> allQuotes() async => quotes;
  @override
  Future<Set<String>> favorites(String owner) async => {...?_favorites[owner]};
  @override
  Future<void> setFavorite(String owner, String quoteId, bool value) async {
    final set = _favorites.putIfAbsent(owner, () => {});
    value ? set.add(quoteId) : set.remove(quoteId);
  }

  @override
  Future<String?> setting(String key) async => _settings[key];
  @override
  Future<void> setSetting(String key, String value) async =>
      _settings[key] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An Android phone whose reader has, or has not, allowed notifications.
class _Phone extends LockScreen {
  _Phone({this.allows = true});
  bool allows;
  bool enabled = false;
  int asked = 0;
  int settingsOpened = 0;
  int lockSettingsOpened = 0;

  LockScreenStatus get _now => !enabled
      ? LockScreenStatus.off
      : allows
      ? LockScreenStatus.on
      : LockScreenStatus.blocked;

  @override
  bool get supported => true;
  @override
  Future<bool> allowed() async => allows;
  @override
  Future<LockScreenStatus> status() async => _now;
  @override
  Future<LockScreenStatus> enable() async {
    asked++;
    enabled = true;
    return _now;
  }

  @override
  Future<LockScreenStatus> disable() async {
    enabled = false;
    return _now;
  }

  @override
  Future<void> refresh() async {}
  @override
  Future<void> openSettings() async => settingsOpened++;
  @override
  Future<void> openLockScreenSettings() async => lockSettingsOpened++;
}

/// A widget on which "Calm" was tapped while the app was closed.
/// A phone that can pin, running an app whose Android side is out of date.
class _StaleBridge extends KuralWidgetBridge {
  @override
  Future<bool> canPin() async => true;
}

class _TappedBridge extends KuralWidgetBridge {
  String? chosen = 'calm';

  @override
  Future<String?> takeChosenMood() async {
    final mood = chosen;
    chosen = null;
    return mood;
  }
}

/// A catalog that fails to open the first time, like a locked database.
class _FlakyStore extends _MemoryStore {
  _FlakyStore(super.quotes);
  bool fail = true;

  @override
  Future<void> open() async {
    if (fail) {
      fail = false;
      throw StateError('database is busy');
    }
  }
}

/// A Pro reader whose collections live in memory instead of Supabase.
class _ProController extends KuralController {
  _ProController(CatalogStore store, {super.lockScreen, super.widgetBridge})
    : super(store: store);
  final _lists = <MoodCollection>[];

  @override
  bool get isPro => true;
  @override
  bool get signedIn => true;
  @override
  List<MoodCollection> get collections => List.of(_lists);

  @override
  Future<String> createCollection(String name, {String? mood}) async {
    final id = 'c${_lists.length + 1}';
    _lists.add(MoodCollection(id, name.trim(), mood));
    notifyListeners();
    return id;
  }

  void _replace(String id, MoodCollection Function(MoodCollection) change) {
    final i = _lists.indexWhere((c) => c.id == id);
    _lists[i] = change(_lists[i]);
    notifyListeners();
  }

  @override
  Future<void> renameCollection(String collectionId, String name) async =>
      _replace(
        collectionId,
        (c) => MoodCollection(c.id, name, c.mood, quoteIds: c.quoteIds),
      );

  @override
  Future<void> addToCollection(String collectionId, Quote quote) async =>
      _replace(
        collectionId,
        (c) => MoodCollection(
          c.id,
          c.name,
          c.mood,
          quoteIds: [...c.quoteIds, quote.id],
        ),
      );

  @override
  Future<void> removeFromCollection(String collectionId, Quote quote) async =>
      _replace(
        collectionId,
        (c) => MoodCollection(
          c.id,
          c.name,
          c.mood,
          quoteIds: [...c.quoteIds]..remove(quote.id),
        ),
      );

  @override
  Future<void> deleteCollection(String collectionId) async {
    _lists.removeWhere((c) => c.id == collectionId);
    notifyListeners();
  }
}

/// A signed-in reader whose store sells the three plans.
class _ShopController extends KuralController {
  _ShopController(CatalogStore store) : super(store: store);

  @override
  bool get signedIn => true;
  @override
  bool get billingAvailable => true;
  @override
  Future<List<PlanOption>> plans() async => const [
    PlanOption(kind: PlanKind.monthly, priceString: '\$2.00', price: 2),
    PlanOption(
      kind: PlanKind.quarter,
      priceString: '\$5.00',
      price: 5,
      trialDays: 7,
    ),
    PlanOption(
      kind: PlanKind.annual,
      priceString: '\$12.00',
      price: 12,
      trialDays: 7,
    ),
  ];
}

void main() {
  final catalog =
      (jsonDecode(File('assets/data/quotes.json').readAsStringSync()) as List)
          .map((row) => Quote.fromJson(row as Map<String, dynamic>))
          .toList();

  Future<KuralController> open(
    WidgetTester tester, {
    bool pro = false,
    LockScreen? lockScreen,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _MemoryStore(catalog);
    // A fixed reading order. A random one can put a long quote on top and push
    // the buttons below it past what the page has built.
    await store.setSetting('rotation_seed', 'screens');
    final controller = pro
        ? _ProController(store, lockScreen: lockScreen)
        : KuralController(store: store, lockScreen: lockScreen);
    await controller.initialize();
    await tester.pumpWidget(KuralApp(controller: controller));
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(NavigationDestination, label));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('the three plans show before the store answers', (tester) async {
    final controller = await open(tester);
    showPro(tester.element(find.byType(NavigationBar)), controller);
    await tester.pumpAndSettle();
    for (final plan in ['Monthly', 'Quarterly', 'Yearly']) {
      expect(find.text(plan), findsOneWidget);
    }
    for (final amount in [r'$4.99', r'$12.99', r'$29.99']) {
      expect(find.text(amount), findsOneWidget);
    }
    expect(find.text('Save 13%'), findsOneWidget);
    expect(find.text('Save 49%'), findsOneWidget);
    // Quarterly and Yearly only.
    expect(find.textContaining('7 days free ·'), findsNWidgets(2));
    expect(find.textContaining('Checkout is not available'), findsOneWidget);
    expect(find.textContaining('Subscribe for'), findsNothing);
  });

  testWidgets('store prices replace the listed ones', (tester) async {
    await open(tester);
    final shop = _ShopController(_MemoryStore(catalog));
    showPro(tester.element(find.byType(NavigationBar)), shop);
    await tester.pumpAndSettle();
    expect(find.text(r'$12.00'), findsOneWidget);
    expect(find.text(r'$29.99'), findsNothing);
    expect(find.text('Save 16%'), findsOneWidget);
    expect(find.text('Save 50%'), findsOneWidget);
    expect(find.text('Start 7 days free'), findsOneWidget);
    await tapText(tester, 'Monthly');
    expect(find.text(r'Subscribe for $2.00 per month'), findsOneWidget);
  });

  testWidgets('a saved quote opens from the profile', (tester) async {
    final controller = await open(tester);
    await tab(tester, 'Profile');
    await tapText(tester, 'Saved thoughts');
    expect(find.textContaining('Tap the heart'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await controller.toggleFavorite(catalog.first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Saved thoughts');
    expect(find.text(catalog.first.tamil), findsOneWidget);

    await tapText(tester, 'Saved');
    expect(find.textContaining('Tap the heart'), findsOneWidget);
  });

  testWidgets('chapters list the verses and move on', (tester) async {
    await open(tester);
    await tab(tester, 'Explore');
    await tapText(tester, 'Books');
    await tapText(tester, 'திருக்குறள்');
    final first = catalog.firstWhere((q) => q.number == 1);
    await tapText(tester, first.chapterEnglish);
    expect(find.text(first.tamil), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Next chapter'), 500);
    await tester.tap(find.text('Next chapter'));
    await tester.pumpAndSettle();
    final eleventh = catalog.firstWhere((q) => q.number == 11);
    expect(find.text(eleventh.tamil), findsOneWidget);
  });

  testWidgets('a book is read line by line and a line can be saved', (
    tester,
  ) async {
    final controller = await open(tester);
    await tab(tester, 'Profile');
    await tapText(tester, 'Books');
    await tapText(tester, 'ஆத்திசூடி');
    final first = catalog.firstWhere((q) => q.id == 'aathichoodi-001');
    expect(find.text(first.tamil), findsOneWidget);
    expect(find.text(first.english), findsOneWidget);

    await tester.tap(find.byTooltip('Save').first);
    await tester.pumpAndSettle();
    expect(controller.isFavorite(first), isTrue);

    await tester.tap(find.text(first.tamil));
    await tester.pumpAndSettle();
    expect(find.text('Aathichoodi 1'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('free readers get the start of a book, Pro all of it', (
    tester,
  ) async {
    final free = await open(tester);
    final locked = catalog.firstWhere((q) => q.id == 'aathichoodi-031');
    expect(free.canRead(locked), isFalse);
    expect(free.browse(query: locked.tamil), isNot(contains(locked)));
    expect(free.lockedMatches(query: locked.tamil), greaterThan(0));

    await tab(tester, 'Profile');
    await tapText(tester, 'Books');
    await tapText(tester, 'திருக்குறள்');
    await tester.enterText(find.byType(TextField), '21');
    await tester.pumpAndSettle();
    final chapter = catalog.firstWhere((q) => q.number == 201);
    await tapText(tester, chapter.chapterEnglish);
    expect(find.text('Choose your plan'), findsOneWidget);
    expect(find.text(chapter.tamil), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapText(tester, 'ஆத்திசூடி');
    await tester.scrollUntilVisible(
      find.text('79 more lines are part of Nex30 Pro'),
      500,
    );
    expect(find.text(locked.tamil), findsNothing);
  });

  testWidgets('a Pro reader opens every line', (tester) async {
    final pro = await open(tester, pro: true);
    final late = catalog.firstWhere((q) => q.id == 'aathichoodi-031');
    expect(pro.canRead(late), isTrue);
    expect(pro.lockedMatches(), 0);
  });

  testWidgets('Naaladiyar opens by chapter', (tester) async {
    await open(tester);
    await tab(tester, 'Explore');
    await tapText(tester, 'Books');
    await tester.scrollUntilVisible(find.text('நாலடியார்'), 300);
    await tapText(tester, 'நாலடியார்');
    final first = catalog.firstWhere((q) => q.id == 'naaladiyar-001');
    await tapText(tester, first.chapterEnglish);
    expect(find.text(first.tamil), findsOneWidget);
  });

  testWidgets('the reader chooses a light or dark app', (tester) async {
    final controller = await open(tester);
    Color background() => Theme.of(
      tester.element(find.byType(NavigationBar)),
    ).scaffoldBackgroundColor;

    await tab(tester, 'Profile');
    await tapText(tester, 'Light');
    expect(background(), KuralColors.light.background);
    expect(await controller.store.setting('theme_mode'), 'light');

    await tapText(tester, 'Dark');
    expect(background(), KuralColors.dark.background);
    expect(controller.themeMode, ThemeMode.dark);
  });

  testWidgets('a guest sees the Pro offer and can sign in or register', (
    tester,
  ) async {
    await open(tester);
    await tab(tester, 'Profile');
    await tapText(tester, 'Explore Nex30 Pro');
    expect(find.text('Create account to continue'), findsOneWidget);

    await tapText(tester, 'Already have an account? Sign in');
    expect(find.text('Welcome back'), findsOneWidget);
    await tapText(tester, 'Sign in');
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    await tapText(tester, 'New here? Create an account');
    await tapText(tester, 'Send email code');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('a collection can be filled, renamed and deleted', (
    tester,
  ) async {
    final controller = await open(tester, pro: true);
    await controller.createCollection('Mornings');
    await controller.addToCollection('c1', catalog.first);

    await tab(tester, 'Profile');
    await tapText(tester, 'Collections');
    expect(find.text('1 quote'), findsOneWidget);
    await tapText(tester, 'Mornings');
    expect(find.text(catalog.first.tamil), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tapText(tester, 'Rename');
    await tester.enterText(find.byType(TextField).last, 'Evenings');
    await tapText(tester, 'Save');
    expect(find.text('Evenings'), findsWidgets);

    await tapText(tester, 'Remove');
    expect(find.textContaining('Nothing here yet'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete');
    await tapText(tester, 'Delete collection');
    expect(controller.collections, isEmpty);
    expect(find.textContaining('No collections yet'), findsOneWidget);
  });

  testWidgets('a new collection can be made from a quote', (tester) async {
    final controller = await open(tester, pro: true);
    await tester.tap(find.byTooltip('Quote details').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'New collection');
    await tester.enterText(find.byType(TextField).last, 'Courage');
    await tapText(tester, 'Create');
    expect(controller.collections.single.name, 'Courage');
    expect(controller.collections.single.quoteIds, hasLength(1));
  });

  testWidgets('a locked design is previewed, then offers Pro', (tester) async {
    final controller = await open(tester);
    await tab(tester, 'Widgets');
    await tapText(tester, 'Sunrise');
    expect(find.text('Sunrise design'), findsOneWidget);
    expect(controller.settings.theme, 'glass_dark');

    await tapText(tester, 'Unlock with Pro');
    expect(find.text('Choose your plan'), findsOneWidget);
  });

  testWidgets('a Pro reader picks any design', (tester) async {
    final controller = await open(tester, pro: true);
    await tab(tester, 'Widgets');
    await tapText(tester, 'Palm leaf');
    expect(controller.settings.theme, 'paper');
    expect(find.text('Unlock with Pro'), findsNothing);
  });

  testWidgets('permission is explained before it is asked for', (tester) async {
    final phone = _Phone(allows: false);
    await open(tester, lockScreen: phone);
    await tab(tester, 'Widgets');
    final toggle = find.byType(Switch);
    await tester.ensureVisible(toggle);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tapText(tester, 'Not now');
    expect(phone.asked, 0);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');
    expect(phone.asked, 1);
    expect(find.text('Notifications are off'), findsOneWidget);
    await tapText(tester, 'Open settings');
    expect(phone.settingsOpened, 1);

    // Back from the phone's settings with notifications allowed.
    phone.allows = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('On. Today'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(phone.enabled, isFalse);
  });

  testWidgets('turning it on explains icon-only lock screens', (tester) async {
    final phone = _Phone();
    await open(tester, lockScreen: phone);
    await tab(tester, 'Widgets');
    final toggle = find.byType(Switch);
    await tester.ensureVisible(toggle);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.textContaining('If you only see'), findsOneWidget);
    await tapText(tester, 'Open settings');
    expect(phone.lockSettingsOpened, 1);

    // The same help stays reachable from the card.
    await tapText(tester, 'Only seeing an icon?');
    await tapText(tester, 'Done');
    expect(phone.lockSettingsOpened, 1);
    expect(phone.enabled, isTrue);
  });

  testWidgets('a failed start offers a retry, not an endless spinner', (
    tester,
  ) async {
    final controller = KuralController(
      store: _FlakyStore(catalog),
      lockScreen: _Phone(),
    );
    await tester.pumpWidget(KuralApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('Nex30 could not open.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  test('a daily thought changes at midnight, not before', () {
    final day = thoughtSlot(DateTime(2026, 12, 11), 24);
    expect(thoughtSlot(DateTime(2026, 12, 11, 23, 59), 24), day);
    expect(thoughtSlot(DateTime(2026, 12, 12), 24), day + 1);
  });

  testWidgets('free readers get one thought and see what Pro adds', (
    tester,
  ) async {
    final controller = await open(tester);
    final today = controller.quoteFor('daily')!.id;
    await expectLater(
      controller.showAnother(),
      throwsA(isA<ProAccessRequired>()),
    );
    await tapText(tester, 'See another thought now');
    expect(find.text('Choose your plan'), findsOneWidget);
    expect(controller.quoteFor('daily')!.id, today);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tab(tester, 'Profile');
    await tester.ensureVisible(find.text('Yours free'));
    expect(find.text(proFeatures.first), findsOneWidget);
  });

  testWidgets('a mood picked on Home is the widget\'s mood too', (
    tester,
  ) async {
    final controller = await open(tester, pro: true);
    await tapText(tester, 'Calm');
    expect(controller.settings.mood, 'calm');
    expect(controller.quoteFor('calm')!.emotions, contains('calm'));

    await tab(tester, 'Widgets');
    expect(find.text('✦  Nex30  ·  😌 Calm'), findsOneWidget);
    // The picker is further down the page. Hold on to the page itself, as its
    // heading leaves it while scrolling.
    final page = tester.widget(
      find
          .ancestor(
            of: find.text('Widget Studio'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.scrollUntilVisible(
      find.text('😰 Anxious'),
      300,
      scrollable: find.byWidget(page),
    );
    expect(find.text('😰 Anxious'), findsOneWidget);
  });

  testWidgets('Pro readers can ask for another thought', (tester) async {
    final controller = await open(tester, pro: true);
    final before = controller.quoteFor('daily')!.id;
    await tapText(tester, 'Show another thought');
    expect(controller.quoteFor('daily')!.id, isNot(before));
    await tab(tester, 'Profile');
    expect(find.text('Yours free'), findsNothing);
  });

  test('a mood tapped on the widget is kept by the app', () async {
    final controller = _ProController(
      _MemoryStore(catalog),
      lockScreen: _Phone(),
      widgetBridge: _TappedBridge(),
    );
    await controller.initialize();
    expect(controller.settings.mood, 'calm');
    expect(controller.quoteFor('calm')!.emotions, contains('calm'));
  });

  test('every design exists for Android and the database', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/fynux/nex30/KuralWidgetProvider.kt',
    ).readAsStringSync();
    final database = File(
      'supabase/migrations/20261212000000_widget_designs.sql',
    ).readAsStringSync();
    for (final design in widgetDesigns) {
      expect(database, contains("'${design.id}'"));
      if (!design.pro) continue;
      expect(kotlin, contains('"${design.id}" ->'));
      expect(
        File(
          'android/app/src/main/res/drawable/kural_widget_${design.id}.xml',
        ).existsSync(),
        isTrue,
        reason: design.id,
      );
    }
    expect(hexColor(const Color(0xFF0B1423)), '#0B1423');
  });

  test('an app not yet rebuilt still opens the add widget sheet', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const plugin = MethodChannel('home_widget');
    final calls = <String>[];
    messenger.setMockMethodCallHandler(plugin, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(plugin, null));

    // Nothing answers our own channel, as on a phone before a full rebuild.
    expect(await _StaleBridge().pin(), isTrue);
    expect(calls, ['requestPinWidget']);
  });

  test('server errors read as sentences', () {
    expect(
      friendlyError(
        const AuthException('slow down', code: 'over_email_send_rate_limit'),
      ),
      contains('Wait a minute'),
    );
    expect(
      friendlyError(
        const FunctionException(status: 404, details: {'code': 'NOT_FOUND'}),
      ),
      contains('not available yet'),
    );
    expect(
      friendlyError(const SocketException('Failed host lookup')),
      contains('internet'),
    );
    expect(
      friendlyError(StateError('Sign in before subscribing.')),
      'Sign in before subscribing.',
    );
  });
}
