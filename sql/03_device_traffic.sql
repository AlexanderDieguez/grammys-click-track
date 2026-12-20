-- CT-04. To publish, run lines 8-92 together. The block creates and checks both temporary tables before replacing only the device table.
-- Keep the landing files unchanged during the run. Run E1-F3 (lines 94-123) only after the block succeeds.
-- A1. Select the Day 1 catalog.
USE CATALOG `workspace`;

-- A2. Select the Day 1 schema.
USE SCHEMA grammys_case;
BEGIN
  -- B1. Verify just the two device files against the pinned CT-01 manifest.
  CREATE OR REPLACE TEMP TABLE ct04_inventory AS
  WITH expected AS (
    SELECT * FROM VALUES
      ('desktop_users.csv', '58dac5ecccda1dcb69a93636c5fca86aae60eef46ad8f023ea2e093ef192e055'),
      ('mobile_users.csv', 'b156fe82d0b40ee5b92238e19ce210ba6ffbdf72fc7336a87ee7a8680e9448f7')
    AS manifest(source_file, expected_sha256)
  ), uploaded AS (
    SELECT _metadata.file_name AS source_file, sha2(content, 256) AS actual_sha256
    FROM read_files('/Volumes/workspace/grammys_case/landing/*_users.csv', format => 'binaryFile')
  )
  SELECT coalesce(e.source_file, u.source_file) AS source_file,
         e.expected_sha256, u.actual_sha256,
         CASE WHEN u.source_file IS NULL THEN 'MISSING'
              WHEN e.source_file IS NULL THEN 'EXTRA'
              WHEN u.actual_sha256 = e.expected_sha256 THEN 'MATCH'
              ELSE 'CHANGED' END AS file_status
  FROM expected e FULL OUTER JOIN uploaded u ON e.source_file = u.source_file;

  -- B2. Expect two MATCH rows. Section D enforces this before publication.
  SELECT source_file, file_status, actual_sha256, expected_sha256
  FROM ct04_inventory ORDER BY source_file;

  -- C1. Stack the two GRAMMY.com files. Require the filename and segment to agree.
  CREATE OR REPLACE TEMP TABLE ct04_device_stage AS
  SELECT _metadata.file_name AS source_file, segment, `date` AS activity_date,
         CASE WHEN _metadata.file_name = 'desktop_users.csv' AND segment = 'Desktop Traffic' THEN 'desktop'
              WHEN _metadata.file_name = 'mobile_users.csv' AND segment = 'Mobile Traffic' THEN 'mobile'
         END AS device_type,
         visitors
  FROM read_files(
    '/Volumes/workspace/grammys_case/landing/*_users.csv',
    format => 'csv', header => true, mode => 'FAILFAST', schemaEvolutionMode => 'none',
    schema => 'date DATE, segment STRING, visitors BIGINT'
  );

  -- C2. Expect 515 dates per device and 91 in Q2. Check segment labels and counts.
  SELECT source_file, segment, device_type, count(*) AS row_count,
         count(DISTINCT activity_date) AS days_seen,
         min(activity_date) AS first_day, max(activity_date) AS last_day,
         count(DISTINCT CASE WHEN activity_date BETWEEN DATE '2023-04-01' AND DATE '2023-06-30'
                             THEN activity_date END) AS q2_days,
         sum(CASE WHEN activity_date BETWEEN DATE '2023-04-01' AND DATE '2023-06-30'
                  THEN visitors ELSE 0 END) AS q2_visitors
  FROM ct04_device_stage
  GROUP BY source_file, segment, device_type ORDER BY device_type;

  -- C3. Expect zero invalid or duplicate keys.
  SELECT device_type, activity_date, count(*) AS rows_per_key
  FROM ct04_device_stage
  GROUP BY device_type, activity_date
  HAVING count(*) <> 1 OR device_type IS NULL OR activity_date IS NULL
     OR activity_date NOT BETWEEN DATE '2022-02-01' AND DATE '2023-06-30'
     OR count_if(visitors IS NULL OR visitors < 0) > 0;

  -- D. Validate both temporary tables before replacing the published table.

  IF (SELECT count(*) FROM ct04_inventory) <> 2
     OR (SELECT count(*) FROM ct04_inventory WHERE file_status <> 'MATCH') > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-04: check both device files and rerun the full block (lines 8-92).';
  END IF;

  IF (SELECT count(*) FROM ct04_device_stage) <> 1030
     OR (SELECT count(*) FROM ct04_device_stage
         WHERE device_type IS NULL OR activity_date IS NULL
            OR activity_date NOT BETWEEN DATE '2022-02-01' AND DATE '2023-06-30'
            OR visitors IS NULL OR visitors < 0) > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-04: check segment labels, dates, visitor values and row counts.';
  END IF;

  IF (SELECT count(*) FROM (
        SELECT device_type FROM ct04_device_stage
        GROUP BY device_type
        HAVING count(*) = 515 AND count(DISTINCT activity_date) = 515
           AND count_if(activity_date BETWEEN DATE '2023-04-01' AND DATE '2023-06-30') = 91
      ) AS valid_devices) <> 2 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-04: check for duplicate or missing device dates.';
  END IF;

  CREATE OR REPLACE TABLE workspace.grammys_case.daily_device_traffic
  USING DELTA
  COMMENT 'GRAMMY.com only. One row per date and device. Both mobile and desktop counts come from device feeds. No age breakdown.'
  AS SELECT activity_date, device_type, visitors FROM ct04_device_stage;
END;

-- E1. Document the complete device window.
ALTER TABLE workspace.grammys_case.daily_device_traffic ALTER COLUMN activity_date
  COMMENT 'Daily reporting date from 2022-02-01 through 2023-06-30. Q2 2023 includes April, May and June.';

-- E2. Document the device categories.
ALTER TABLE workspace.grammys_case.daily_device_traffic ALTER COLUMN device_type
  COMMENT 'Device category from the corresponding mobile_users.csv or desktop_users.csv feed. Values are mobile and desktop.';

-- E3. Document units and aggregation.
ALTER TABLE workspace.grammys_case.daily_device_traffic ALTER COLUMN visitors
  COMMENT 'Daily device visitor count. For period share, divide counts for a device by counts for both devices over the same dates. People may repeat.';

-- F1. Confirm three documented columns.
DESCRIBE TABLE workspace.grammys_case.daily_device_traffic;

-- F2. Record both published rows. Q2 totals are 454782 desktop and 973700 mobile.
SELECT device_type, count(*) AS row_count, count(DISTINCT activity_date) AS days_seen,
       min(activity_date) AS first_day, max(activity_date) AS last_day,
       count(DISTINCT CASE WHEN activity_date BETWEEN DATE '2023-04-01' AND DATE '2023-06-30'
                           THEN activity_date END) AS q2_days,
       sum(CASE WHEN activity_date BETWEEN DATE '2023-04-01' AND DATE '2023-06-30'
                THEN visitors ELSE 0 END) AS q2_visitors
FROM workspace.grammys_case.daily_device_traffic
GROUP BY device_type ORDER BY device_type;

-- F3. Expect zero rows.
SELECT device_type, activity_date, count(*) AS rows_per_key
FROM workspace.grammys_case.daily_device_traffic
GROUP BY device_type, activity_date
HAVING device_type IS NULL OR activity_date IS NULL OR count(*) <> 1;