import 'package:flutter/material.dart';

import '../../models/models.dart';

/// A picture for every choice, so a screen can be read at a glance.
typedef OptionArt = (IconData, Color);

// Icon shapes carry the meaning; the widgets apply the active theme tint.
const _green = Color(0xFF0F766E);
const _teal = _green;
const _blue = _green;
const _sky = _green;
const _indigo = _green;
const _violet = _green;
const _pink = _green;
const _red = _green;
const _orange = _green;
const _amber = _green;
const _slate = _green;

/// First match wins, so the narrow patterns come before the broad ones.
final List<(RegExp, OptionArt)> _words = [
  for (final (pattern, art) in <(String, OptionArt)>[
    (r'^easy', (Icons.sentiment_very_satisfied, _green)),
    (r'about right|^right|manageable|okay', (Icons.sentiment_satisfied, _sky)),
    (r'difficult|too hard', (Icons.sentiment_dissatisfied, _orange)),
    (r'no time', (Icons.schedule, _amber)),
    (r'too tired', (Icons.battery_2_bar, _orange)),
    (r'forgot', (Icons.notifications_off, _amber)),
    (r'not today', (Icons.event_busy, _red)),
    (r'travel', (Icons.flight_takeoff, _sky)),
    (r'not sure|decide later', (Icons.help_outline, _slate)),
    (r'gentle daily reminders', (Icons.notifications_active, _amber)),
    (r'bite-size', (Icons.checklist, _green)),
    (r'weekly planning', (Icons.event_note, _blue)),
    (r'ai progress', (Icons.auto_awesome, _violet)),
    (r'busy schedule', (Icons.event_busy, _red)),
    (r'forgetting', (Icons.notifications_off, _amber)),
    (r'low energy', (Icons.battery_2_bar, _orange)),
    (r'unclear|knowing what', (Icons.signpost, _blue)),
    (r'too much|unsorted', (Icons.layers, _violet)),
    (r'social media', (Icons.thumb_up, _blue)),
    (r'video', (Icons.play_circle, _red)),
    (r'games', (Icons.sports_esports, _violet)),
    (r'messaging', (Icons.chat_bubble, _green)),
    (r'news', (Icons.newspaper, _slate)),
    (r'waking|morning', (Icons.wb_sunny, _amber)),
    (r'meal|lunch|food|breakfast', (Icons.restaurant, _orange)),
    (r'work or study', (Icons.work, _blue)),
    (r'evening|before bed|2[0-3]:00', (Icons.nights_stay, _indigo)),
    (r'in bed|sleep', (Icons.bed, _indigo)),
    (r'late screens|phone|screen', (Icons.phone_android, _teal)),
    (r'irregular|finding time', (Icons.schedule, _amber)),
    (r'busy mind', (Icons.psychology, _violet)),
    (r'late work', (Icons.work_history, _red)),
    (r'up to 5|about 10$|about 20|cig|smok', (Icons.smoking_rooms, _slate)),
    (r'minute|^\d+ ?m(in)?$', (Icons.timer, _teal)),
    (r'hour', (Icons.hourglass_bottom, _sky)),
    (r'every ?day', (Icons.today, _green)),
    (r'\d days?$|days a week', (Icons.date_range, _blue)),
    (r'just starting|new to', (Icons.spa, _green)),
    (r'basics', (Icons.trending_up, _teal)),
    (r'comfortable|already', (Icons.verified, _blue)),
    (r'save|savings', (Icons.savings, _green)),
    (r'spend less', (Icons.content_cut, _orange)),
    (r'debt|repay', (Icons.credit_card_off, _red)),
    (r'spending|budget', (Icons.pie_chart, _violet)),
    (r'months|end of the year', (Icons.event, _blue)),
    (r'no date|flexible', (Icons.all_inclusive, _slate)),
    (r'it varies', (Icons.shuffle, _slate)),
    (r'walk', (Icons.directions_walk, _green)),
    (r'run', (Icons.directions_run, _orange)),
    (r'gym|strength|workout', (Icons.fitness_center, _red)),
    (r'yoga|calm|meditat', (Icons.self_improvement, _violet)),
    (r'sport', (Icons.sports_soccer, _sky)),
    (r'after a break', (Icons.replay, _amber)),
    (r'getting there', (Icons.directions, _sky)),
    (r'consisten', (Icons.repeat, _teal)),
    (r'grow at|promotion', (Icons.trending_up, _green)),
    (r'job|career', (Icons.work_outline, _blue)),
    (r'freelance|code|coding|app\b|website', (Icons.laptop_mac, _indigo)),
    (r'business|shop', (Icons.storefront, _orange)),
    (r'idea', (Icons.lightbulb, _amber)),
    (r'doctor|health worker|pharmacist', (Icons.medical_services, _red)),
    (r'family|parents|children', (Icons.family_restroom, _pink)),
    (r'friend|meeting people|social event', (Icons.groups, _sky)),
    (r'speak|talk', (Icons.record_voice_over, _violet)),
    (r'college|school|study|learn|exam', (Icons.school, _indigo)),
    (r'read|book', (Icons.menu_book, _orange)),
    (r'english|language', (Icons.translate, _sky)),
    (
      r'smart casual|formal|traditional|simple|dress|wardrobe',
      (Icons.checkroom, _pink),
    ),
    (r'very little|nothing for now', (Icons.remove_circle_outline, _slate)),
    (r'small things|buy', (Icons.shopping_bag, _pink)),
    (r'drink|alcohol|take a break', (Icons.no_drinks, _teal)),
    (r'money|income|earn|invest', (Icons.payments, _green)),
    (r'travel|visit|trip', (Icons.flight_takeoff, _sky)),
    (r'water', (Icons.water_drop, _sky)),
    (r'write|journal|blog', (Icons.edit_note, _violet)),
    (r'cook', (Icons.soup_kitchen, _orange)),
    (r'music|guitar|piano|sing', (Icons.music_note, _pink)),
    (r'house|home|room|clean|tidy', (Icons.home, _teal)),
    (r'^work$', (Icons.work, _blue)),
    (r'done or not', (Icons.check_circle, _green)),
    (r'a number', (Icons.pin, _blue)),
    (r'a timer', (Icons.timer, _teal)),
    (r'^steps$', (Icons.checklist, _violet)),
    (r'weekdays', (Icons.work_history, _indigo)),
    (r'pick days', (Icons.edit_calendar, _violet)),
    (r'times a week', (Icons.repeat, _teal)),
    (r'afternoon', (Icons.light_mode, _orange)),
    (r'no reminder', (Icons.notifications_off, _slate)),
    (r'custom', (Icons.edit, _violet)),
    (r'routine', (Icons.repeat, _teal)),
    (r'target|total', (Icons.flag, _green)),
    (r'project', (Icons.account_tree, _indigo)),
  ])
    (RegExp(pattern, caseSensitive: false), art),
];

OptionArt? _match(String text) {
  for (final (pattern, art) in _words) {
    if (pattern.hasMatch(text)) return art;
  }
  return null;
}

OptionArt optionArt(String label) {
  for (final area in LifeArea.values) {
    if (area.label == label) return (areaIcon(area), areaTint(area));
  }
  return _match(label) ?? (Icons.star_outline, _slate);
}

IconData areaIcon(LifeArea area) => switch (area) {
  LifeArea.digital => Icons.smartphone,
  LifeArea.learning => Icons.menu_book,
  LifeArea.confidence => Icons.checkroom,
  LifeArea.money => Icons.attach_money,
  LifeArea.wellbeing => Icons.favorite_outline,
  LifeArea.fitness => Icons.fitness_center,
  LifeArea.relationships => Icons.people_outline,
  LifeArea.career => Icons.work_outline,
  LifeArea.other => Icons.auto_awesome,
};

Color areaTint(LifeArea area) => switch (area) {
  LifeArea.digital => _teal,
  LifeArea.learning => _indigo,
  LifeArea.confidence => _pink,
  LifeArea.money => _green,
  LifeArea.wellbeing => _sky,
  LifeArea.fitness => _red,
  LifeArea.relationships => _violet,
  LifeArea.career => _blue,
  LifeArea.other => _orange,
};

const _resolutions = <String, OptionArt>{
  'screen_time': (Icons.phone_android, _teal),
  'english': (Icons.translate, _sky),
  'learn': (Icons.school, _indigo),
  'reading': (Icons.menu_book, _orange),
  'dressing': (Icons.checkroom, _pink),
  'confidence': (Icons.record_voice_over, _violet),
  'grooming': (Icons.face_retouching_natural, _pink),
  'money': (Icons.savings, _green),
  'earn_more': (Icons.payments, _green),
  'sleep': (Icons.bedtime, _indigo),
  'smoking': (Icons.smoke_free, _red),
  'move': (Icons.directions_walk, _amber),
  'gym': (Icons.fitness_center, _red),
  'calm': (Icons.self_improvement, _violet),
  'family': (Icons.family_restroom, _pink),
  'friends': (Icons.groups, _sky),
  'career': (Icons.work_outline, _blue),
  'business_ideas': (Icons.lightbulb, _amber),
  'drinking': (Icons.no_drinks, _teal),
};

/// The picture for one step: what it says, else its resolution's.
OptionArt actionArt(String title, String id, String goalTitle, LifeArea area) =>
    _match(title) ?? resolutionArt(id, goalTitle, area);

/// The picture for a resolution: its own, or one guessed from what they typed.
OptionArt resolutionArt(String id, String title, LifeArea area) =>
    _resolutions[id] ?? _match(title) ?? (areaIcon(area), areaTint(area));
