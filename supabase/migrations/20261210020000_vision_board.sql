-- Vision Board: a cover and a short "why" on a resolution. The cover is a
-- built-in id or the name of a photo that stays on the person's phone, so
-- nothing goes to Storage. An empty string means the card was removed.
alter table public.goals
  add column vision_image_url text check (char_length(vision_image_url) <= 200),
  add column vision_why text check (char_length(vision_why) <= 140);
