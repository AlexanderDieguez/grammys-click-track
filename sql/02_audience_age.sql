-- CT-03. Run lines 8-90 together. This block creates both temporary tables, checks them, and publishes the age table.
-- Keep the landing files unchanged during this run. Run E1-F3 (lines 92-118) only after the block succeeds.
-- A1. Select the project catalog if needed. The source paths and publish target are fully qualified.
USE CATALOG `workspace`;

-- A2. Select the project schema if needed.
USE SCHEMA grammys_case;
BEGIN
  -- B1. Verify just the two age files against the pinned CT-01 manifest.
  CREATE OR REPLACE TEMP TABLE ct03_inventory AS
  WITH expected AS (
    SELECT * FROM VALUES
      ('grammys_age_demographics.csv', 'd9f0b6bd7d6142f3a2f4e3ba24ba588360be99056f5f3b2326926e8065095cd3'),
      ('tra_age_demographics.csv', '9c9713ea60bc2c72e5e25d8e09c2c5f46a548bfb91c707f8fb502b5bcec28059')
    AS manifest(source_file, expected_sha256)
  ), uploaded AS (
    SELECT _metadata.file_name AS source_file, sha2(content, 256) AS actual_sha256
    FROM read_files('/Volumes/workspace/grammys_case/landing/*_age_demographics.csv',
                    format => 'binaryFile')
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
  FROM ct03_inventory ORDER BY source_file;

  -- C1. Stack two undated profiles. Keep full precision and the original 0-100 scale.
  CREATE OR REPLACE TEMP TABLE ct03_age_stage AS
  SELECT _metadata.file_name AS source_file,
         CASE _metadata.file_name
           WHEN 'grammys_age_demographics.csv' THEN 'GRAMMY.com'
           WHEN 'tra_age_demographics.csv' THEN 'RecordingAcademy.com'
         END AS site_name,
         age_group, pct_visitors
  FROM read_files(
    '/Volumes/workspace/grammys_case/landing/*_age_demographics.csv',
    format => 'csv', header => true, mode => 'FAILFAST', schemaEvolutionMode => 'none',
    schema => 'age_group STRING, pct_visitors DOUBLE'
  );

  -- C2. Each property needs six distinct bands and a total within 0.000001 points of 100.
  SELECT source_file, site_name, count(*) AS row_count, count(DISTINCT age_group) AS bands,
         sum(pct_visitors) AS total_pct,
         round(sum(CASE WHEN age_group IN ('18-24','25-34') THEN pct_visitors ELSE 0 END), 2) AS pct_18_34
  FROM ct03_age_stage
  GROUP BY source_file, site_name ORDER BY site_name;

  -- C3. Expect zero invalid or duplicate keys.
  SELECT site_name, age_group, count(*) AS rows_per_key
  FROM ct03_age_stage
  GROUP BY site_name, age_group
  HAVING count(*) <> 1 OR site_name IS NULL OR age_group IS NULL
     OR age_group NOT IN ('18-24','25-34','35-44','45-54','55-64','65+')
     OR count_if(pct_visitors IS NULL OR pct_visitors NOT BETWEEN 0 AND 100) > 0;

  -- D. Validate both temporary tables before replacing the published table.

  IF (SELECT count(*) FROM ct03_inventory) <> 2
     OR (SELECT count(*) FROM ct03_inventory WHERE file_status <> 'MATCH') > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-03: check both age files and rerun B1 onward.';
  END IF;

  IF (SELECT count(*) FROM ct03_age_stage) <> 12
     OR (SELECT count(*) FROM ct03_age_stage
         WHERE site_name IS NULL OR age_group IS NULL
            OR age_group NOT IN ('18-24','25-34','35-44','45-54','55-64','65+')
            OR pct_visitors IS NULL OR pct_visitors NOT BETWEEN 0 AND 100) > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-03: check age labels, percentages and row counts.';
  END IF;

  IF (SELECT count(*) FROM (
        SELECT site_name FROM ct03_age_stage
        GROUP BY site_name
        HAVING count(*) = 6 AND count(DISTINCT age_group) = 6
           AND abs(sum(pct_visitors) - 100) <= 0.000001
      ) AS valid_sites) <> 2 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CT-03: check for duplicate bands or an incorrect total per site.';
  END IF;

  CREATE OR REPLACE TABLE workspace.grammys_case.audience_age_profile
  USING DELTA
  COMMENT 'One undated audience share per property and age band. There are no individual visitor records or device breakdowns.'
  AS SELECT site_name, age_group, pct_visitors FROM ct03_age_stage;
END;

-- E1. Document the property labels.
ALTER TABLE workspace.grammys_case.audience_age_profile ALTER COLUMN site_name
  COMMENT 'GRAMMY.com comes from the grammys age file and RecordingAcademy.com from the tra age file.';

-- E2. Document the band labels.
ALTER TABLE workspace.grammys_case.audience_age_profile ALTER COLUMN age_group
  COMMENT 'Age band in years. Ages 18 through 34 include the 18-24 and 25-34 bands.';

-- E3. Document units and aggregation.
ALTER TABLE workspace.grammys_case.audience_age_profile ALTER COLUMN pct_visitors
  COMMENT 'Share of this property audience on a 0 to 100 scale. Sum disjoint bands within one property.';

-- F1. Confirm three documented columns.
DESCRIBE TABLE workspace.grammys_case.audience_age_profile;

-- F2. Record both published rows. Expected totals 100 and 18-34 shares 51.50 and 53.27.
SELECT site_name, count(*) AS row_count, count(DISTINCT age_group) AS bands,
       round(sum(pct_visitors), 6) AS total_pct,
       round(sum(CASE WHEN age_group IN ('18-24','25-34') THEN pct_visitors ELSE 0 END), 2) AS pct_18_34
FROM workspace.grammys_case.audience_age_profile
GROUP BY site_name ORDER BY site_name;

-- F3. Expect zero rows.
SELECT site_name, age_group, count(*) AS rows_per_key
FROM workspace.grammys_case.audience_age_profile
GROUP BY site_name, age_group
HAVING site_name IS NULL OR age_group IS NULL OR count(*) <> 1;