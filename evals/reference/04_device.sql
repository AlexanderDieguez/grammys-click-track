-- CT-04. GRAMMY.com only. Sum daily device counts, with no cross-day deduplication.
-- R1. Confirm the overall date range and Q2 coverage for each device.
SELECT device_type, count(*) AS rows_seen, count(DISTINCT activity_date) AS dates_seen,
       min(activity_date) AS first_day, max(activity_date) AS last_day,
       count(DISTINCT CASE WHEN activity_date BETWEEN DATE '2023-04-01' AND DATE '2023-06-30'
                           THEN activity_date END) AS q2_dates
FROM workspace.grammys_case.daily_device_traffic
GROUP BY device_type ORDER BY device_type;

-- R2. Both terms use the same device source and window. Keep desktop in the denominator.
WITH quarter_counts AS (
  SELECT sum(CASE WHEN device_type = 'mobile' THEN visitors ELSE 0 END) AS mobile_count,
         sum(CASE WHEN device_type = 'desktop' THEN visitors ELSE 0 END) AS desktop_count,
         count(*) AS device_days, count(DISTINCT activity_date) AS dates_seen
  FROM workspace.grammys_case.daily_device_traffic
  WHERE activity_date BETWEEN DATE '2023-04-01' AND DATE '2023-06-30'
)
SELECT device_days, dates_seen, mobile_count, desktop_count,
       mobile_count + desktop_count AS total_count,
       round(100.0 * mobile_count / nullif(mobile_count + desktop_count, 0), 2) AS mobile_pct,
       round(100.0 * desktop_count / nullif(mobile_count + desktop_count, 0), 2) AS desktop_pct
FROM quarter_counts;