-- Allow the new widget designs. The "own widget settings" policy still limits
-- free accounts to glass_dark.
alter table public.widget_preferences
  drop constraint widget_preferences_theme_check;
alter table public.widget_preferences
  add constraint widget_preferences_theme_check check (theme in
    ('glass_dark', 'midnight', 'teal', 'sunrise', 'forest', 'rose', 'paper',
     'ink'));
