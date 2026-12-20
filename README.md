# GRAMMYs Click Track

## Overview

How did audience engagement change when the Recording Academy split its website into GRAMMY.com and RecordingAcademy.com in February 2022? My original Python analysis found that the combined site had a 41.58% bounce rate before the split. Afterward, the rate was 40.16% on GRAMMY.com and 33.67% on RecordingAcademy.com. [Explore the original analysis](docs/original-analysis/AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb).

I'm building **Click Track** so a digital strategist can ask follow-up questions about my GRAMMYs analysis without writing SQL. For example, how did bounce rates compare in the first month after the split? The Databricks Genie agent will let the analyst inspect the SQL behind each answer and check it against the original analysis.

The [site-period view](sql/01_site_periods.sql) separates the combined site from the two properties reporting from February 1, 2022 onward. [Source files and setup](data/README.md) • [Technical design](docs/DESIGN.md) • [Implementation plan](docs/PLANNING.md)

## Check the analysis

Mobile accounted for **68.16%** of GRAMMY.com's daily device visitor counts in Q2 2023. Both device feeds cover all 91 days. The web engagement feeds end on May 31, so the calculation uses only the [device data](docs/DESIGN.md#data-contracts). A person who visits on several days can contribute to each day's count.

1. Follow the [source setup](data/README.md) to upload the six CSVs and build the daily web view. Keep the uploads unchanged during the checks. The SQL examples use the `workspace` catalog.
2. Open the [age script](sql/02_audience_age.sql) and [device script](sql/03_device_traffic.sql) in separate Databricks SQL queries on a serverless warehouse. In each query, run A1 through A2, then select the entire block from `BEGIN` through the outer `END;` and run it together. Each block verifies its two files, checks the staged rows and replaces its own Delta table. After it succeeds, run E1 through F3 to document and verify the table.
3. Run the reference queries for [web engagement](evals/reference/02_web.sql), [audience age](evals/reference/03_age.sql) and [device mix](evals/reference/04_device.sql). Compare the results with the [Pandas check](checks/verify_snapshot.py), which reads the six CSVs directly. To run the check locally, install Pandas and set `CLICK_TRACK_DATA` to the directory containing the CSVs.

## Project Structure

```text
grammys-click-track/
├── checks/
│   └── verify_snapshot.py # Independent calculations from the CSVs
├── data/
│   └── README.md          # Source inventory, checksums, and upload steps
├── docs/
│   ├── DESIGN.md          # Architecture, data contracts, and metric definitions
│   ├── PLANNING.md        # Seven implementation PRs and their acceptance criteria
│   └── original-analysis/
│       └── AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb
├── evals/reference/       # SQL checks for web, age, and device data
├── sql/
│   ├── 01_site_periods.sql   # Web feeds and site-period view
│   ├── 02_audience_age.sql   # Undated age profiles by property
│   └── 03_device_traffic.sql # Daily GRAMMY.com counts by device
└── README.md
```
