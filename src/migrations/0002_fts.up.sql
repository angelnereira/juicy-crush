-- 0002_fts.up.sql — índices de búsqueda local (ADR-007).
-- Dos tokenizadores porque cubren necesidades distintas:
--   * unicode61 remove_diacritics=2  -> búsqueda insensible a acentos ("cafe" ~ "café")
--   * trigram                        -> substrings ("vert" dentro de "vertigo")
-- Ambas tablas son DERIVADAS: se reconstruyen con fts_reindex() desde las
-- tablas canónicas; por eso su DOWN es reversable sin pérdida.

CREATE VIRTUAL TABLE IF NOT EXISTS fts_track USING fts5(
    title,
    channel,
    tags,
    lyrics,
    tokenize = 'unicode61 remove_diacritics 2'
);

CREATE VIRTUAL TABLE IF NOT EXISTS fts_track_trigram USING fts5(
    title,
    channel,
    tags,
    lyrics,
    tokenize = 'trigram'
);
