/**
 * Changing drinking habits can need medical care: stopping or cutting down
 * suddenly can be dangerous. A general model must not plan it, so these
 * requests are refused before it is called. Mirrors `mentionsAlcohol` in
 * lib/domain/catalog.dart.
 */
const ALCOHOL =
  /\b(alcohol\w*|beers?|wines?|liquor|booz\w*|vodka|whiske?y|arrack|toddy|sobriety|sober|drunk)\b|\bdrink(ing|s)?\b(?!(\s+(more|less|enough|too much))?(\s+of)?\s+(water|tea|coffee|juice|milk|soda|soft))/i;

export const mentionsAlcohol = (...values: unknown[]) =>
  values.some((v) => ALCOHOL.test(String(v ?? "")));
