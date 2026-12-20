# Click Track - Module Design

> **Status:** Click Track's first prototype (`v0.1.0`) is in development. The original Python analysis and all three data sources are complete. The daily web view, audience age table and device traffic table are ready for Genie configuration and the first benchmark run. [Implementation plan](PLANNING.md)

## 1. Executive summary

In February 2022, GRAMMY.com changed from a combined website to one of two properties serving different audiences. **Click Track** will let a digital strategy analyst advising Recording Academy leadership ask follow-up questions about the split in plain English, inspect the generated SQL, and check the answer against the original Python analysis. A reviewer without workspace access will be able to follow similar questions through a public demo and reference query. I'm following Databricks Academy's [Building Reliable Conversational Agents with Genie](https://www.databricks.com/training/catalog/building-reliable-conversational-agents-with-genie-5222) and applying what I learn to my original GRAMMYs analysis.

The [original assignment notebook](original-analysis/AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb) is preserved with its submitted code and saved outputs. I completed the original analysis through Arizona State University's Summer 2026 Global Career Accelerator Program and earned 100% on the assignment. I'm using the notebook's results to check whether Genie can answer the same questions correctly.

| Module | Responsibility | Planned implementation |
| --- | --- | --- |
| Source preparation | Identify the snapshot, model the website split, and preserve each source's unit of observation. | [CT-01](PLANNING.md#ct-01), [CT-03](PLANNING.md#ct-03), [CT-04](PLANNING.md#ct-04) |
| Metric definitions | Specify the population, denominator, and time window for each answer. | [CT-02](PLANNING.md#ct-02) through [CT-04](PLANNING.md#ct-04) |
| Conversational analytics | Configure a native Genie agent over the three curated sources and refine its interpretation of analyst questions. | [CT-05](PLANNING.md#ct-05), [CT-06](PLANNING.md#ct-06) |
| Evaluation and release | Compare observed answers with independent references and publish a walkthrough. | [CT-05](PLANNING.md#ct-05) through [CT-07](PLANNING.md#ct-07) |

## 2. Architecture

```mermaid
flowchart TD
    V["Six CSVs in a Unity Catalog volume"] --> W["Two daily web feeds"]
    V --> A["Two audience age profiles"]
    V --> D["Two daily device feeds"]
    W --> B["bronze_web_daily"]
    B --> P["daily_web_performance"]
    A --> AP["audience_age_profile"]
    D --> DT["daily_device_traffic"]
    P --> G["Click Track Genie agent"]
    AP --> G
    DT --> G
    G --> O["Observed SQL and answer"]
    R["Independent reference SQL or grading note"] --> E["Benchmark comparison"]
    O --> E
```

The prototype uses a personal Databricks Free Edition workspace and a serverless SQL warehouse. The [source manifest](../data/README.md) identifies the six CSVs in `/Volumes/<catalog>/grammys_case/landing/`. The [web load](../sql/01_site_periods.sql) checks all six hashes and stages the two daily feeds with explicit types. It validates the staged rows before replacing `grammys_case.bronze_web_daily`, a managed Delta table. The standard SQL view `grammys_case.daily_web_performance` assigns each row to a reporting property. The catalog name depends on the workspace.

<a id="data-contracts"></a>

### 2.1 Data contracts

| Queryable source | Inputs and key | Coverage and interpretation |
| --- | --- | --- |
| `daily_web_performance` · view over `bronze_web_daily` | `grammy_live_web_analytics.csv` and `ra_live_web_analytics.csv`. One row per source file and activity date. | The historical GRAMMY feed covers 2,342 days, from January 1, 2017, through May 31, 2023. The Recording Academy feed starts February 1, 2022. Stack the feeds vertically and keep the reporting property on each row. |
| `audience_age_profile` · Delta table | `grammys_age_demographics.csv` and `tra_age_demographics.csv`. One row per site and age band. | Six bands per site. Percentages are on a 0-100 scale and sum to 100 per site within rounding tolerance. The files contain neither dates nor individual visitor counts. |
| `daily_device_traffic` · Delta table | `desktop_users.csv` and `mobile_users.csv`. One row per activity date and device type. | GRAMMY.com only. Both series cover 515 dates, from February 1, 2022, through June 30, 2023. Use the device feeds for both parts of a device share. |

**Site-period rule.** A row from the Recording Academy feed receives `ra_post_split`. A row from the GRAMMY feed before February 1, 2022, receives `combined_pre_split`. The remaining GRAMMY rows receive `grammy_post_split`. January 31 therefore has one combined-site row and February 1 has two property rows. An inner join on date would drop the pre-split days and put both post-split properties on the same row. [Pinned source snapshot](https://github.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/tree/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/datasets)

**What the overlap revealed.** I found 485 dates with two reporting properties. On 12 of those dates, the two sources disagree on `awards_week`. For a question about traffic during awards week, the choice of property can change which days count. I kept each feed's original flag in the view.

**Audience age.** The [age table](../sql/02_audience_age.sql) uses `site_name` and `age_group` as its key. Each `pct_visitors` value gives the percentage of that site's audience in one age band. The [reference queries](../evals/reference/03_age.sql) show that the largest difference between sites is 2.03 percentage points. Visitors aged 25 through 34 account for 26.16% of the RecordingAcademy.com audience and 24.13% of the GRAMMY.com audience. The profiles are undated, so they cannot show a change over time.

**Device mix.** The [device table](../sql/03_device_traffic.sql) uses `activity_date` and `device_type` as its key. Each `visitors` value counts GRAMMY.com visitors for one device category on one day. The web feeds end on May 31, 2023, so using them for Q2 would leave out June. The [device queries](../evals/reference/04_device.sql) use the mobile and desktop feeds for all 91 days. A person can contribute to the count on multiple days.

**What Genie will see.** The web source for the first agent will be `daily_web_performance`. Its column comments explain the site labels and the scope of visitor counts. A metric view becomes useful if multiple consumers need to share aggregate definitions such as session-weighted bounce rate.

<a id="metric-definitions"></a>

## 3. Metric definitions

These are reference results from the recovered assignment data. A Databricks run can verify the implementation against them.

| Analyst question | Calculation | Reference result |
| --- | --- | --- |
| How much higher was traffic on source-flagged days? | In the historical GRAMMY feed, divide mean daily visitors for `awards_night = 1` by mean daily visitors for `awards_night = 0`. Round after dividing. | 13 flagged days and 2,329 other days give **42.904111x**. |
| How did engagement differ across properties? | Within each site period, calculate `100 * SUM(bounced_sessions) / SUM(sessions)`. For duration, reproduce the notebook's unweighted mean of daily average session durations. | For the combined site, GRAMMY.com, and the Recording Academy, respectively: bounce **41.58%, 40.16%, 33.67%** and duration **102.85 s, 82.99 s, 128.50 s**. Counts are **1,857, 485, 485** site-days. |
| How many pages did visitors view per session? | Task 6 plots daily `pageviews / sessions`. For a typical day, take the unweighted mean of those daily ratios. For the full period, divide total pageviews by total sessions. | New checks in combined, GRAMMY.com and Academy order. Daily means **1.5891, 2.1383, 2.7834**. Period ratios **1.8606, 2.2533, 2.7793**. |
| What share of each audience was aged 18-34? | Add the 18-24 and 25-34 percentages within each site profile. | **51.50%** GRAMMYs and **53.27%** Recording Academy. |
| What share of GRAMMY.com device traffic was mobile in Q2 2023? | Sum mobile visitor counts over April 1 through June 30 and divide by summed mobile plus desktop counts over those same 91 days. | **973,700 / 1,428,482 = 68.16%**. A visitor can appear on multiple days. |

**Comparability.** Pageviews include repeat views. I kept the two pre-split days with fewer pageviews than sessions and the June 2022 spike. The original charts show daily ratios. The period summaries are additional checks. Keep full precision until display. A bounce rate weights sessions, while the notebook gives each day equal weight for duration. Comparisons across different periods describe changes and cannot establish causation.

**What the event flag measures.** The historical feed flags November 15, 2022, a nominations announcement. For "How much traffic did the ceremony get?", Genie should ask which event the analyst means or explain that a ceremony-only answer requires a verified awards calendar. It can give the 42.90x result when it identifies the source flag and comparison population. [Recording Academy announcement](https://www.grammy.com/news/2023-grammys-air-date-nominations-announced-65th-grammy-awards/)

<a id="genie-configuration"></a>

## 4. Genie Space design and authoring

### 4.1 Audience and decision

A digital strategy analyst is preparing a briefing for Ray Starck, the VP of Digital Strategy in the assignment, and Recording Academy leadership. Should the two sites stay separate, recombine, or improve navigation between them? Click Track will help the analyst check the evidence. The maintainer verifies the numbers and reviews unsupported claims.

### 4.2 Authoring process

I adapted the six steps in Databricks Academy's *Creating and Exploring a Genie Space*, Part 1, to this project. The current [Genie Agent](https://docs.databricks.com/aws/en/genie-agents/set-up) is the Genie Space in the course.

| Step | How I will apply it |
| --- | --- |
| 1. Define the decision and questions | Use Tasks 3 through 9 and LevelUp to draft questions about traffic, pages per session, bounce, duration, age, mobile share and the limits of the evidence. Treat these as assignment-derived until a user validates them. |
| 2. Select the smallest data set | Attach only the three objects in Section 2.1. Each answers a question at its own level of detail. Joining age shares or two device rows to a site-day could repeat counts. |
| 3. Describe the data | Retain Unity Catalog comments. After the baseline, test agent-specific synonyms such as "legacy site" for `combined_pre_split` only if the evidence warrants them. The historical GRAMMY feed spans both GRAMMY periods. |
| 4. Define business rules in SQL | Keep independent reference SQL in `evals/reference/`. After measurement, consider a SQL expression for session-weighted bounce or a separate example with date parameters. Keep evaluation prompts out of teaching examples. |
| 5. Use brief global guidance | Reserve text for behavior such as asking which event a user means or labeling coverage. Keep each calculation in one definition. |
| 6. Evaluate and iterate | Inspect generated SQL and answers, review feedback in Monitor, change one thing and rerun the same cases. Seek a fresh phrasing from another user when available. |

### 4.3 Boundaries and baseline

If asked for age by device, age-specific engagement, or unique annual visitors, explain the missing joint observations or identifiers. The separate AMA image supplies no queryable competitor feed. Device counts cover June 2023, while web engagement stops on May 31. Label partial periods explicitly. The 13 historical event flags include nominations. Ask for a verified calendar for a ceremony-only analysis.

CT-05 measures an uncurated Genie agent over curated Unity Catalog data. Record defaults, automatically added context and the selected mode. Defer optional suggestions, agent-specific metadata, synonyms, SQL examples, expressions and instructions until the baseline is archived. Keep exact setup notes in `genie/setup.md`. The live configuration stays in Databricks. Consider a metric view in a separate experiment if a shared KPI needs one definition across consumers or if repeated aggregation errors warrant it.

[Authoring guidance](https://docs.databricks.com/aws/en/genie-agents/best-practices) · [Implementation steps](PLANNING.md#ct-05)

<a id="evaluation"></a>

## 5. Evaluation

| Check | Evidence to retain | When |
| --- | --- | --- |
| Data and SQL reconciliation | Source counts, unique keys, boundary dates, and query results matched against the original Pandas calculations. Capture the query and observed results in the same change. | CT-01 through CT-04 |
| Baseline | Freeze 8-10 case IDs and independent SQL answers or grading notes before adding teaching examples. Record data snapshot, configuration revision, run date, mode, passed/total, and case-level outcomes. | CT-05 |
| Curation | Change one observed misunderstanding and rerun the same cases on the same snapshot. Keep exact test prompts out of teaching examples. Inspect a fresh paraphrase and preserve any regression. | CT-06 |
| Walkthrough | Show a real question, the generated SQL and result, and the reference check. Test a conversational follow-up separately from the benchmark suite. | CT-07 |

Record exploratory conversations separately. Keep any platform rating alongside the independent review of SQL and wording. Explain disagreements. For the event-day case, a correct number with an incorrect "ceremony nights" label misses part of the question. Use both reference SQL and a written criterion covering that distinction. Record the actual result even when the score stays the same. [Databricks benchmark documentation](https://docs.databricks.com/aws/en/genie-agents/monitor)

<a id="repository-structure"></a>

## 6. Repository structure

Target layout for v0.1.0. The first documentation change adds the design, plan, and original notebook. The seven implementation PRs add the data, SQL, Genie, evaluation, and demo files as the work lands.

```text
grammys-click-track/
├── README.md
├── LICENSE
├── docs/
│   ├── DESIGN.md
│   ├── PLANNING.md
│   ├── original-analysis/
│   │   └── AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb
│   └── demo.md
├── checks/
│   └── verify_snapshot.py # Independent Pandas check against the six files
├── data/
│   └── README.md          # Source manifest and upload steps
├── sql/
│   ├── 01_site_periods.sql # Web feed load and site periods
│   ├── 02_audience_age.sql # Undated audience profiles
│   └── 03_device_traffic.sql # Daily GRAMMY.com device counts
├── genie/
│   ├── setup.md           # Workspace configuration
│   ├── instructions.md    # Metric definitions and answer guidance
│   └── examples/          # Queries used to teach Genie
└── evals/
    ├── cases.csv          # Benchmark questions and grading criteria
    ├── reference/         # SQL for independently checked answers
    └── runs/              # Dated baseline and tuned results
```

At release, the root README links to the original notebook, the public walkthrough, and the benchmark results.

**Reading the original submission.** Tasks 1-5 explore traffic and the site split. Tasks 6-8 examine engagement and demographics. Task 9 gives the business recommendation, followed by the AMA comparison. The notebook includes saved tables and PNG chart outputs. GitHub shows a static notebook preview. For a local replay, start Jupyter in the notebook's directory with Pandas and Plotly installed, place the six source files under `datasets/`, and place the separate AMA dashboard under `figs/TheAMAs.png` to display the assignment's reference image. [Original dashboard](https://github.com/seoyeong643/Grammy-Awards-Website-Audience-Analysis/blob/d3fbe1d62adca6d6c1c9a859913abcb8f8c63065/figs/TheAMAs.png) · [GitHub notebook rendering](https://docs.github.com/en/repositories/working-with-files/using-files/working-with-non-code-files#working-with-jupyter-notebook-files-on-github)

<a id="documentation-maintenance"></a>

## 7. Documentation maintenance

Change the relevant design section in the commit that changes a data contract, metric, configuration, or evaluation method. For example, a future ceremony calendar would introduce a new source and metric definition. That change belongs in Sections 2-3 alongside the new query and its tests. A spelling correction can stand on its own.

Keep task status, PR links, dependencies, and revised acceptance criteria in the [implementation plan](PLANNING.md). Keep measured results in the dated run report. When a result changes a design decision, link that report or PR from the affected section and record why the design changed. Git history preserves the earlier specification under these stable filenames.
