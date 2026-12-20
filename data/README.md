# Click Track data sources

The original assignment used six CSVs. I recovered copies from a public repository and used the submitted notebook's code and saved outputs to check the web data. The hashes below identify the recovered files. The original course downloads are unavailable for a byte comparison. [Recovery snapshot at `d3fbe1d6`](https://github.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/tree/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets) · [Original analysis](../docs/original-analysis/AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb)

## Source inventory

Each filename links to its raw contents at the pinned revision. Counts exclude the header. Use the singular `grammy_live_web_analytics.csv` from the notebook's read operation.

| Original CSV | One row represents | Coverage | Rows |
| --- | --- | --- | ---: |
| [`grammy_live_web_analytics.csv`](https://raw.githubusercontent.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets/grammy_live_web_analytics.csv) | Historical GRAMMY feed · day | 2017-01-01 to 2023-05-31 | 2,342 |
| [`ra_live_web_analytics.csv`](https://raw.githubusercontent.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets/ra_live_web_analytics.csv) | Recording Academy · day | 2022-02-01 to 2023-05-31 | 485 |
| [`grammys_age_demographics.csv`](https://raw.githubusercontent.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets/grammys_age_demographics.csv) | GRAMMYs · age band | Undated profile | 6 |
| [`tra_age_demographics.csv`](https://raw.githubusercontent.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets/tra_age_demographics.csv) | Recording Academy · age band | Undated profile | 6 |
| [`desktop_users.csv`](https://raw.githubusercontent.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets/desktop_users.csv) | GRAMMY.com · desktop day | 2022-02-01 to 2023-06-30 | 515 |
| [`mobile_users.csv`](https://raw.githubusercontent.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets/mobile_users.csv) | GRAMMY.com · mobile day | 2022-02-01 to 2023-06-30 | 515 |

## SHA-256

These digests use the unmodified file bytes. Save the raw files with their original names and line endings.

```text
f0b9d75ad530db8550d46cd38fd39e2324a730f4cfc55afc84136a93b0643aa7  grammy_live_web_analytics.csv
3bedeb64c51e52f0ea4e24d517ec085459a17cefdef38b549db2277a0a1ec9dd  ra_live_web_analytics.csv
d9f0b6bd7d6142f3a2f4e3ba24ba588360be99056f5f3b2326926e8065095cd3  grammys_age_demographics.csv
9c9713ea60bc2c72e5e25d8e09c2c5f46a548bfb91c707f8fb502b5bcec28059  tra_age_demographics.csv
58dac5ecccda1dcb69a93636c5fca86aae60eef46ad8f023ea2e093ef192e055  desktop_users.csv
b156fe82d0b40ee5b92238e19ce210ba6ffbdf72fc7336a87ee7a8680e9448f7  mobile_users.csv
```

## Reproduce the site-period model

1. Open the [site-period SQL](../sql/01_site_periods.sql) in a Databricks SQL editor query attached to a serverless SQL warehouse. Choose a writable catalog. If it differs from `workspace`, change the catalog in A1 and the paths in B1 and C1 in your working copy.
2. Run A1 through A5. Choose **New → Add or upload data → Upload files to a volume**. Select the six CSVs, use the exact path from A5 (`/Volumes/<catalog>/grammys_case/landing/`), and upload to the volume root.
3. In the same query and warehouse, run B1 and B2. Expect six `MATCH` results. Resolve any differences before loading. Run C1 through C5 to inspect coverage, unique source/date pairs, and the overlap.
4. Select D from `BEGIN` through `END;` as one statement. It validates and replaces the managed Delta table `grammys_case.bronze_web_daily`. Run E to create the regular SQL view `grammys_case.daily_web_performance`. These two objects belong to this project.
5. Run F1 through G2 and record the split, key checks, and counts. Repeat B1 through G2 against the same uploads and compare both runs. Expected counts are 1,857 combined, 485 GRAMMY.com, and 485 Recording Academy site-days.

The daily web feeds share a schema and are stacked. One day can describe two different properties. The two age profiles have no day key and the device feeds describe GRAMMY.com only. CT-03 and CT-04 handle those pairs separately. [Data contracts](../docs/DESIGN.md#data-contracts)