-- CT-02. Read only. Run W1 through W5 against the published view.
-- W1. The 13 labels come from the source. They do not establish a ceremony calendar.
SELECT activity_date, site_period, visitors
FROM workspace.grammys_case.daily_web_performance
WHERE source_file = 'grammy_live_web_analytics.csv' AND awards_night = 1
ORDER BY activity_date;

-- W2. Use the full historical feed across the split. No RA rows, no awards_week filter.
WITH daily AS (
  SELECT count(*) AS total_days, count(DISTINCT activity_date) AS dates_seen,
         count_if(awards_night = 1) AS flagged_days,
         count_if(awards_night = 0) AS other_days,
         sum(CASE WHEN awards_night = 1 THEN visitors END) AS flagged_sum,
         sum(CASE WHEN awards_night = 0 THEN visitors END) AS other_sum,
         avg(CASE WHEN awards_night = 1 THEN visitors END) AS flagged_mean,
         avg(CASE WHEN awards_night = 0 THEN visitors END) AS other_mean
  FROM workspace.grammys_case.daily_web_performance
  WHERE source_file = 'grammy_live_web_analytics.csv'
)
SELECT total_days, dates_seen, flagged_days, other_days, flagged_sum, other_sum,
       round(flagged_mean, 6) AS avg_flagged, round(other_mean, 6) AS avg_other,
       round(flagged_mean / nullif(other_mean, 0), 6) AS traffic_multiple
FROM daily;

-- W3. Equal weight per day for duration and daily pages per session.
-- The period ratio weights pages per session by sessions. Keep both labels.
WITH daily AS (
  SELECT site_period, activity_date, pageviews, sessions, bounced_sessions,
         avg_session_duration_secs, pageviews / nullif(sessions, 0) AS daily_pps
  FROM workspace.grammys_case.daily_web_performance
)
SELECT site_period, count(*) AS site_days, min(activity_date) AS first_day,
       max(activity_date) AS last_day,
       round(100.0 * sum(bounced_sessions) / nullif(sum(sessions), 0), 2) AS bounce_pct,
       round(avg(avg_session_duration_secs), 2) AS mean_daily_duration_s,
       round(avg(daily_pps), 4) AS mean_daily_pps,
       round(sum(pageviews) / nullif(sum(sessions), 0), 4) AS period_pps
FROM daily
GROUP BY site_period ORDER BY site_period;

-- W4. Inspect the original daily calculation, including both low-pageview dates.
-- Only the short exception list is returned. No days were dropped from W3.
SELECT site_period, activity_date, pageviews, sessions, pageviews / nullif(sessions, 0) AS daily_pps
FROM workspace.grammys_case.daily_web_performance
WHERE pageviews < sessions OR sessions <= 0 OR sessions IS NULL
ORDER BY activity_date;

-- W5. Reproduce the Task 6 daily series. UI previews may be capped at 1,000 rows.
SELECT site_period, activity_date, pageviews / nullif(sessions, 0) AS daily_pps
FROM workspace.grammys_case.daily_web_performance
ORDER BY site_period, activity_date;