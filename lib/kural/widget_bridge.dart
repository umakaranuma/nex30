import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'quote.dart';
import 'widget_designs.dart';

/// Shared storage contract for Flutter, Android RemoteViews and iOS WidgetKit.
class KuralWidgetBridge {
  static const appGroup = 'group.com.fynux.nex30.kuralwidget';
  static const androidProvider = 'KuralWidgetProvider';
  static const iosWidget = 'KuralWidget';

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
  }) async {
    if (!supported) return;
    final design = designById(isPro ? settings.theme : 'glass_dark');
    final values = <String, Object>{
      'active_quote_ta': active.tamil,
      'active_quote_en': active.english,
      'active_author': active.tamilSource,
      'active_mood': isPro ? settings.mood : 'daily',
      'widget_language': settings.language,
      'widget_theme': design.id,
      'widget_bg_start': hexColor(design.start),
      'widget_bg_end': hexColor(design.end),
      'widget_text': hexColor(design.text),
      'widget_muted': hexColor(design.muted),
      'widget_accent': hexColor(design.accent),
      'widget_font': isPro ? settings.font : 'noto_sans',
      'widget_refresh_rate': isPro ? settings.refreshRate : 'daily',
      'is_pro': isPro,
    };
    for (final entry in values.entries) {
      await HomeWidget.saveWidgetData(entry.key, entry.value);
    }
    for (final mood in const ['daily', 'sad', 'focus', 'calm']) {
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

  Future<void> pin() async {
    if (await canPin()) {
      await HomeWidget.requestPinWidget(androidName: androidProvider);
    }
  }
}
