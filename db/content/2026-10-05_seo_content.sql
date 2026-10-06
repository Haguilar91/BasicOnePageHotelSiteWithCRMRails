-- SEO content updates for hotelmesondelbosque.com.mx (2026-10-05).
--
-- Applies the page-text changes that accompany the SEO code changes. These are
-- the same edits you could make in Avo > Page contents; this script just makes
-- them in one go. Safe to run more than once.
--
-- Records are looked up by `key`, never by id, so this works against the
-- production database even though its ids differ from dev's.
--
-- Not covered here, because they aren't plain text:
--   * "Imagen para compartir" (og_image): upload it in Avo > Page contents > global.
--   * Duplicate rooms: review those in Avo; this script doesn't touch rooms.
--
-- Run on the Pi (back up first):
--   cp /home/deploy/Sites/Hotel/storage/production.sqlite3 ~/production-$(date +%F).sqlite3
--   sqlite3 /home/deploy/Sites/Hotel/storage/production.sqlite3 < 2026-10-05_seo_content.sql

BEGIN;

-- Page-content records the site reads but that may not exist yet.
INSERT INTO page_contents (key, title, created_at, updated_at)
SELECT k.key, k.title, datetime('now'), datetime('now')
FROM (
  SELECT 'services_subtitle' AS key, 'Título de la sección de servicios' AS title
  UNION ALL SELECT 'address_line', 'Dirección (calle y colonia)'
) AS k
WHERE NOT EXISTS (SELECT 1 FROM page_contents p WHERE p.key = k.key);

-- One translated value per key and locale. English must be set explicitly:
-- without its own row it falls back to the Spanish text.
INSERT INTO mobility_text_translations
  (key, locale, translatable_type, translatable_id, value, created_at, updated_at)
SELECT 'content', v.locale, 'PageContent', p.id, v.value, datetime('now'), datetime('now')
FROM (
  -- H2 of the services section (was "Experiencias Extraordinarias").
  SELECT 'services_subtitle' AS key, 'es' AS locale, 'Servicios del Hotel en el Centro de Querétaro' AS value
  UNION ALL SELECT 'services_subtitle', 'en', 'Hotel Services in Downtown Querétaro'

  -- Street and neighbourhood only: city, state, postcode and country are now
  -- separate fields in the structured data.
  UNION ALL SELECT 'address_line', 'es', 'Calle Ignacio Allende Norte 82, Centro Histórico'
  UNION ALL SELECT 'address_line', 'en', 'Calle Ignacio Allende Norte 82, Centro Histórico'
) AS v
JOIN page_contents p ON p.key = v.key
WHERE true
ON CONFLICT (translatable_id, translatable_type, locale, key)
DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at;

-- A stored meta description overrides the new per-locale default in the
-- translation files. Clearing it lets the new copy show; the record itself
-- stays, so it can still be filled in from Avo later.
DELETE FROM mobility_text_translations
WHERE translatable_type = 'PageContent'
  AND key = 'content'
  AND translatable_id IN (SELECT id FROM page_contents WHERE key = 'meta_description');

COMMIT;

-- ---------------------------------------------------------------------------
-- Optional: fill in the values, uncomment, and run separately.
-- ---------------------------------------------------------------------------

-- Coordinates for the structured data. Copy them from the hotel's pin in
-- Google Maps (right-click the pin; the first number is latitude).
--
-- INSERT INTO page_contents (key, title, created_at, updated_at)
-- SELECT k.key, k.title, datetime('now'), datetime('now')
-- FROM (SELECT 'geo_latitude' AS key, 'Latitud' AS title
--       UNION ALL SELECT 'geo_longitude', 'Longitud') AS k
-- WHERE NOT EXISTS (SELECT 1 FROM page_contents p WHERE p.key = k.key);
--
-- INSERT INTO mobility_text_translations
--   (key, locale, translatable_type, translatable_id, value, created_at, updated_at)
-- SELECT 'content', 'es', 'PageContent', p.id, v.value, datetime('now'), datetime('now')
-- FROM (SELECT 'geo_latitude' AS key, 'LATITUDE_HERE' AS value
--       UNION ALL SELECT 'geo_longitude', 'LONGITUDE_HERE') AS v
-- JOIN page_contents p ON p.key = v.key
-- WHERE true
-- ON CONFLICT (translatable_id, translatable_type, locale, key)
-- DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at;

-- Contact email (currently info@hotelmeson.com, which isn't on the site's domain).
--
-- UPDATE mobility_text_translations SET value = 'EMAIL_HERE', updated_at = datetime('now')
-- WHERE translatable_type = 'PageContent' AND key = 'content'
--   AND translatable_id = (SELECT id FROM page_contents WHERE key = 'contact_email');
