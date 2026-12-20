# GRAMMYs Click Track

## Overview

How did audience engagement change when the Recording Academy split its website into GRAMMY.com and RecordingAcademy.com in February 2022? My original Python analysis found that the combined site had a 41.58% bounce rate before the split. Afterward, the rate was 40.16% on GRAMMY.com and 33.67% on RecordingAcademy.com. [Explore the original analysis](docs/original-analysis/AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb).

I'm building **Click Track** so a digital strategist can ask follow-up questions about my GRAMMYs analysis without writing SQL. For example, how did bounce rates compare in the first month after the split? The Databricks Genie agent will let the analyst inspect the SQL behind each answer and check it against the original analysis.

The [site-period view](sql/01_site_periods.sql) separates the combined site from the two properties reporting from February 1, 2022 onward. [Source files and setup](data/README.md) • [Technical design](docs/DESIGN.md) • [Implementation plan](docs/PLANNING.md)

## Project Structure

```text
grammys-click-track/
├── data/
│   └── README.md          # Source inventory, checksums, and upload steps
├── docs/
│   ├── DESIGN.md          # Architecture, data contracts, and metric definitions
│   ├── PLANNING.md        # Seven implementation PRs and their acceptance criteria
│   └── original-analysis/
│       └── AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb
├── sql/
│   └── 01_site_periods.sql # Web feed load, site-period view, and data checks
└── README.md
```
