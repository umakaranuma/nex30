import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:home_widget/home_widget.dart';

import 'quote.dart';
import 'widget_designs.dart';

/// Shared storage contract for Flutter, Android RemoteViews and iOS WidgetKit.
class KuralWidgetBridge {
  static const appGroup = 'group.com.fynux.nex30.kuralwidget';
  static const androidProvider = 'KuralWidgetProvider';
  static const iosWidget = 'KuralWidget';
  static const _android = MethodChannel('com.fynux.nex30/widget');

  bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> initialize() async {
    if (!supported) return;
    if (Platform.isIOS) await HomeWidget.setAppGroupId(appGroup);
  }

  Future<void> publish({
    required Quote active,
    required List<Quote> visibleQuotes,
    required WidgetSettings settings,
    required bool isPro,
    String seed = '',
    // 'system', 'light' or 'dark', as chosen under Appearance.
    String appearance = 'system',
  }) async {
    if (!supported) return;
    final design = designById(isPro ? settings.theme : 'glass_dark');
    final light = design.on(Brightness.light);
    final values = <String, Object>{
      'active_quote_ta': active.tamil,
      'active_quote_en': active.english,
      'active_author': active.tamilSource,
      'active_mood': isPro ? settings.mood : 'daily',
      'widget_language': settings.language,
      'widget_theme': design.id,
      'widget_bg_start': hexColor(design.start),
      'widget_bg_middle': hexColor(design.middle),
      'widget_bg_end': hexColor(design.end),
      'widget_text': hexColor(design.text),
      'widget_muted': hexColor(design.muted),
      'widget_accent': hexColor(design.accent),
      // The widget picks between the two itself, as the phone may change
      // while the app is closed.
      'widget_appearance': appearance,
      'widget_light_bg_start': hexColor(light.start),
      'widget_light_bg_middle': hexColor(light.middle),
      'widget_light_bg_end': hexColor(light.end),
      'widget_light_text': hexColor(light.text),
      'widget_light_muted': hexColor(light.muted),
      'widget_light_accent': hexColor(light.accent),
      'widget_font': isPro ? settings.font : 'noto_sans',
      'widget_refresh_rate': isPro ? settings.refreshRate : 'daily',
      'is_pro': isPro,
    };
    for (final entry in values.entries) {
      await HomeWidget.saveWidgetData(entry.key, entry.value);
    }
    for (final mood in moods) {
      final choices = widgetPool(visibleQuotes, mood, seed: seed);
      await HomeWidget.saveWidgetData(
        'pool_$mood',
        jsonEncode([
          for (final q in choices)
            {'ta': q.tamil, 'en': q.english, 'author': q.tamilSource},
        ]),
      );
    }
    await HomeWidget.updateWidget(
      androidName: androidProvider,
      iOSName: iosWidget,
    );
  }

  /// How many times a Pro reader asked for a new thought, here or natively.
  Future<int?> skips() async =>
      supported ? await HomeWidget.getWidgetData<int>('thought_skips') : null;

  Future<void> saveSkips(int value) async {
    if (!supported) return;
    await HomeWidget.saveWidgetData<int>('thought_skips', value);
  }

  /// The mood last tapped on the widget or lock screen, handed over once.
  Future<String?> takeChosenMood() async {
    if (!supported) return null;
    final mood = await HomeWidget.getWidgetData<String>('chosen_mood');
    if (mood != null) {
      await HomeWidget.saveWidgetData<String>('chosen_mood', null);
    }
    return mood;
  }

  Future<bool> canPin() async =>
      supported &&
      Platform.isAndroid &&
      (await HomeWidget.isRequestPinWidgetSupported() ?? false);

  /// Opens the phone's "Add to home screen" sheet with a picture of this
  /// reader's widget. False when the phone has no such sheet.
  Future<bool> pin() async {
    if (!await canPin()) return false;
    try {
      await _android.invokeMethod<void>('pin');
    } catch (error) {
      // home_widget's request opens the same sheet, only with a plain sample.
      // Needed when new Dart is hot reloaded into an app not yet rebuilt.
      debugPrint('Widget picture not sent: $error');
      await HomeWidget.requestPinWidget(androidName: androidProvider);
    }
    return true;
  }
}
