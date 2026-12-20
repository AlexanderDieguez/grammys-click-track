-- A1. Set the project catalog.
USE CATALOG `workspace`;

-- A2. Create an isolated schema in that catalog.
CREATE SCHEMA IF NOT EXISTS grammys_case;

-- A3. Set the schema for this session.
USE SCHEMA grammys_case;

-- A4. Create the managed landing volume.
CREATE VOLUME IF NOT EXISTS landing;

-- A5. Confirm the destination, then pause for the six-file upload.
SELECT current_catalog() AS catalog_name, current_schema() AS schema_name,
       concat('/Volumes/', current_catalog(), '/grammys_case/landing/') AS upload_path;

-- B1. Compare the uploaded files with the recovered snapshot, including extra CSVs.
CREATE OR REPLACE TEMP TABLE ct01_inventory AS
WITH expected AS (
  SELECT * FROM VALUES
    ('desktop_users.csv', '58dac5ecccda1dcb69a93636c5fca86aae60eef46ad8f023ea2e093ef192e055'),
    ('grammy_live_web_analytics.csv', 'f0b9d75ad530db8550d46cd38fd39e2324a730f4cfc55afc84136a93b0643aa7'),
    ('grammys_age_demographics.csv', 'd9f0b6bd7d6142f3a2f4e3ba24ba588360be99056f5f3b2326926e8065095cd3'),
    ('mobile_users.csv', 'b156fe82d0b40ee5b92238e19ce210ba6ffbdf72fc7336a87ee7a8680e9448f7'),
    ('ra_live_web_analytics.csv', '3bedeb64c51e52f0ea4e24d517ec085459a17cefdef38b549db2277a0a1ec9dd'),
    ('tra_age_demographics.csv', '9c9713ea60bc2c72e5e25d8e09c2c5f46a548bfb91c707f8fb502b5bcec28059')
  AS manifest(source_file, expected_sha256)
), uploaded AS (
  SELECT _metadata.file_name AS source_file, sha2(content, 256) AS actual_sha256
  FROM read_files('/Volumes/workspace/grammys_case/landing/*.csv', format => 'binaryFile')
)
SELECT coalesce(e.source_file, u.source_file) AS source_file,
       e.expected_sha256, u.actual_sha256,
       CASE
         WHEN u.source_file IS NULL THEN 'MISSING'
         WHEN e.source_file IS NULL THEN 'EXTRA'
         WHEN u.actual_sha256 = e.expected_sha256 THEN 'MATCH'
         ELSE 'CHANGED'
       END AS file_status
FROM expected e FULL OUTER JOIN uploaded u ON e.source_file = u.source_file;

-- B2. Require exactly six MATCH rows before staging.
SELECT source_file, file_status, actual_sha256, expected_sha256
FROM ct01_inventory ORDER BY source_file;

-- C1. Read only the two web feeds. Keep the filename as part of the key.
CREATE OR REPLACE TEMP TABLE ct01_web_stage AS
SELECT _metadata.file_name AS source_file, `date` AS activity_date,
       visitors, pageviews, sessions, bounced_sessions,
       avg_session_duration_secs, awards_week, awards_night
FROM read_files(
  '/Volumes/workspace/grammys_case/landing/*_live_web_analytics.csv',
  format => 'csv',
  header => true,
  mode => 'FAILFAST',
  schemaEvolutionMode => 'none',
  schema => 'date DATE, visitors BIGINT, pageviews BIGINT, sessions BIGINT, bounced_sessions BIGINT, avg_session_duration_secs INT, awards_week INT, awards_night INT'
);

-- C2. Preview both sides of the cutover.
SELECT * FROM ct01_web_stage
WHERE activity_date IN (DATE '2022-01-31', DATE '2022-02-01')
ORDER BY activity_date, source_file;

-- C3. Profile each source separately before publishing.
SELECT source_file, count(*) AS row_count, count(DISTINCT activity_date) AS days_seen,
       min(activity_date) AS first_day, max(activity_date) AS last_day,
       min(visitors) AS min_visitors, max(visitors) AS max_visitors,
       count_if(pageviews < sessions) AS low_pageview_days
FROM ct01_web_stage
GROUP BY source_file ORDER BY source_file;

-- C4. A date can have two rows. A source/date pair must have exactly one.
SELECT source_file, activity_date, count(*) AS rows_per_key
FROM ct01_web_stage
GROUP BY source_file, activity_date
HAVING count(*) > 1;

-- C5. Keep each feed's event labels when the two feeds disagree.
WITH by_day AS (
  SELECT activity_date, count(*) AS source_count,
         min(awards_week) AS low_week, max(awards_week) AS high_week
  FROM ct01_web_stage GROUP BY activity_date
)
SELECT count_if(source_count = 1) AS single_source_dates,
       count_if(source_count = 2) AS shared_dates,
       count_if(low_week <> high_week) AS different_week_flags
FROM by_day;

-- D. Select this entire BEGIN ... END block as one statement.
-- Check the inventory, date coverage, uniqueness and required values before replacement.
BEGIN
  IF (SELECT count(*) FROM ct01_inventory) <> 6
     OR (SELECT count(*) FROM ct01_inventory WHERE file_status <> 'MATCH') > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-01: check the six CSVs and rerun B1 onward.';
  END IF;

  IF (SELECT count(*) FROM ct01_web_stage) <> 2827
     OR (SELECT count(DISTINCT activity_date) FROM ct01_web_stage
         WHERE source_file = 'grammy_live_web_analytics.csv'
           AND activity_date BETWEEN DATE '2017-01-01' AND DATE '2023-05-31') <> 2342
     OR (SELECT count(DISTINCT activity_date) FROM ct01_web_stage
         WHERE source_file = 'ra_live_web_analytics.csv'
           AND activity_date BETWEEN DATE '2022-02-01' AND DATE '2023-05-31') <> 485 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-01: check coverage, source names and duplicate source/date keys.';
  END IF;

  IF (SELECT count(*) FROM ct01_web_stage
      WHERE source_file IS NULL OR activity_date IS NULL
         OR visitors IS NULL OR visitors < 0
         OR pageviews IS NULL OR pageviews < 0
         OR sessions IS NULL OR sessions <= 0
         OR bounced_sessions IS NULL OR bounced_sessions NOT BETWEEN 0 AND sessions
         OR avg_session_duration_secs IS NULL OR avg_session_duration_secs < 0
         OR awards_week IS NULL OR awards_week NOT IN (0, 1)
         OR awards_night IS NULL OR awards_night NOT IN (0, 1)) > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-01: check nulls, metric ranges and event flags.';
  END IF;

  CREATE OR REPLACE TABLE grammys_case.bronze_web_daily
  USING DELTA
  COMMENT 'Daily web snapshot. Each source_file and activity_date pair appears once.'
  AS SELECT source_file, activity_date, visitors, pageviews, sessions, bounced_sessions,
            avg_session_duration_secs, awards_week, awards_night
     FROM ct01_web_stage;
END;

-- E. A single site-period definition for downstream queries.
CREATE OR REPLACE VIEW grammys_case.daily_web_performance (
  source_file COMMENT 'Original CSV. The historical GRAMMY feed spans the website split.',
  activity_date COMMENT 'Reporting date. Two properties report on each date after the split.',
  site_period COMMENT 'combined_pre_split is the former shared site. grammy_post_split and ra_post_split are the successor properties.',
  visitors COMMENT 'Daily site visitors. A visitor may appear on multiple days or properties.',
  pageviews COMMENT 'Pages viewed during the reporting day.',
  sessions COMMENT 'Sessions on this property and date.',
  bounced_sessions COMMENT 'Sessions classified as bounces by the source.',
  avg_session_duration_secs COMMENT 'Daily average session duration in seconds.',
  awards_week COMMENT 'Week flag supplied by each source. Values can differ on the same date.',
  awards_night COMMENT 'Source event flag. Flagged dates can include nomination announcements.'
)
COMMENT 'One row per reporting property per day. The two properties first report separately on 2022-02-01.'
AS
SELECT source_file, activity_date,
       CASE
         WHEN source_file = 'ra_live_web_analytics.csv' THEN 'ra_post_split'
         WHEN source_file = 'grammy_live_web_analytics.csv'
              AND activity_date < DATE '2022-02-01' THEN 'combined_pre_split'
         WHEN source_file = 'grammy_live_web_analytics.csv' THEN 'grammy_post_split'
       END AS site_period,
       visitors, pageviews, sessions, bounced_sessions,
       avg_session_duration_secs, awards_week, awards_night
FROM grammys_case.bronze_web_daily;

-- F1. Inspect the permanent objects.
SHOW TABLES IN grammys_case;

-- F2. Inspect the view columns and their comments.
DESCRIBE TABLE grammys_case.daily_web_performance;

-- F3. Check the published key. Expect zero results.
SELECT source_file, activity_date, count(*) AS rows_per_key
FROM grammys_case.daily_web_performance
GROUP BY source_file, activity_date
HAVING count(*) > 1 OR source_file IS NULL OR activity_date IS NULL;

-- F4. Inspect the three published boundary rows.
SELECT activity_date, source_file, site_period, visitors
FROM grammys_case.daily_web_performance
WHERE activity_date IN (DATE '2022-01-31', DATE '2022-02-01')
ORDER BY activity_date, source_file;

-- G1. Record these three rows in the PR on both runs.
SELECT site_period, count(*) AS row_count, count(DISTINCT activity_date) AS days_seen,
       min(activity_date) AS first_day, max(activity_date) AS last_day
FROM grammys_case.daily_web_performance
GROUP BY site_period ORDER BY site_period;

-- G2. Record these totals on both runs.
SELECT count(*) AS total_rows,
       count(DISTINCT source_file, activity_date) AS distinct_keys,
       count(DISTINCT activity_date) AS calendar_days,
       count_if(site_period IS NULL) AS unclassified
FROM grammys_case.daily_web_performance;