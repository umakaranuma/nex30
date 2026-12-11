-- A Pro reader can set anxious or angry on the widget, not only the first four.
alter table public.widget_preferences
  drop constraint if exists widget_preferences_mood_check;

alter table public.widget_preferences
  add constraint widget_preferences_mood_check check (mood in
    ('daily', 'sad', 'focus', 'calm', 'anxious', 'angry'));
