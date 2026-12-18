# GRAMMYs Click Track

## Overview

How did audience engagement change when the Recording Academy split its website into GRAMMY.com and RecordingAcademy.com in February 2022? My original Python analysis found that the combined site had a 41.58% bounce rate before the split. Afterward, the rate was 40.16% on GRAMMY.com and 33.67% on RecordingAcademy.com. [Explore the original analysis](docs/original-analysis/AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb).

I'm building **Click Track** to let an analyst explore questions like this in plain English through Databricks Genie, inspect the SQL behind each answer, and compare it with the original analysis. The first milestone is modeling the combined site and the two post-split properties in Unity Catalog. [Technical design](docs/DESIGN.md) • [Implementation plan](docs/PLANNING.md)

## Project Structure

```text
grammys-click-track/
├── docs/
│   ├── DESIGN.md           # Architecture, data contracts, and metric definitions
│   ├── PLANNING.md         # Seven proposed commits and their acceptance criteria
│   └── original-analysis/
│       └── AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb
└── README.md
```
