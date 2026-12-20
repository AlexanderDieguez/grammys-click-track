-- CT-03. Read only. No time dimension. Percentages are already on a 0 to 100 scale.
-- R1. Sum within each property at source precision, then round.
SELECT site_name, count(*) AS band_rows, count(DISTINCT age_group) AS bands,
       sum(pct_visitors) AS pct_sum,
       abs(sum(pct_visitors) - 100.0) <= 0.000001 AS within_tolerance,
       round(sum(CASE WHEN age_group IN ('18-24', '25-34')
                      THEN pct_visitors ELSE 0 END), 2) AS share_18_34_pct
FROM workspace.grammys_case.audience_age_profile
GROUP BY site_name ORDER BY site_name;

-- R2. Compare the two undated distributions. Return all ties at the largest gap.
WITH bands AS (
  SELECT age_group,
         max(CASE WHEN site_name = 'GRAMMY.com' THEN pct_visitors END) AS grammy_pct,
         max(CASE WHEN site_name = 'RecordingAcademy.com' THEN pct_visitors END) AS academy_pct
  FROM workspace.grammys_case.audience_age_profile
  GROUP BY age_group
), ranked AS (
  SELECT *, dense_rank() OVER (ORDER BY abs(academy_pct - grammy_pct) DESC) AS gap_rank
  FROM bands
)
SELECT age_group, round(grammy_pct, 2) AS grammy_pct, round(academy_pct, 2) AS academy_pct,
       round(academy_pct - grammy_pct, 2) AS academy_minus_grammy_pp
FROM ranked WHERE gap_rank = 1 ORDER BY age_group;
