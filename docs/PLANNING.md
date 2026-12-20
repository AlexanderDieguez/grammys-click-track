# Click Track - Implementation Planning

**Release target:** `v0.1.0` in five days - the first working prototype of Click Track, a Databricks Genie agent for GRAMMYs and Recording Academy web analytics. [Design specification](DESIGN.md)

## Summary

A digital strategy analyst should be able to ask what changed after the February 2022 website split, inspect the SQL behind an answer, and understand which questions the data can support. A reviewer should be able to see the same evidence on GitHub without a Databricks account.

Each task below is one proposed pull request (PR) and, with squash merging, one commit on `main`. Use as many branch commits as the work needs. The day estimates describe sequencing. The numbers in the acceptance criteria come from the recovered CSVs and original Python analysis. A task becomes complete when its own implementation and evidence land.

I earned 100% on the original assignment during Arizona State University's Summer 2026 Global Career Accelerator Program. Its saved outputs provide reference evidence for the data checks below. CT-05 establishes the agent's first evaluation score. [Original GRAMMYs website analysis notebook](original-analysis/AlexanderDieguez-Analyzing-Website-Performance-Grammys.ipynb)

| Task | Target | Depends on | Reviewable outcome | Status / PR |
| --- | --- | --- | --- | --- |
| [CT-01](#ct-01) | Day 1 | - | Source manifest and site-period model | Complete · [#2](https://github.com/AlexanderDieguez/grammys-click-track/pull/2) |
| [CT-02](#ct-02) | Days 1-2 | CT-01 | Traffic lift reconciled with Pandas | Planned |
| [CT-03](#ct-03) | Day 2 | CT-01 landing setup | Audience profiles by property | Planned |
| [CT-04](#ct-04) | Day 2 | CT-01 landing setup | Device mix by reporting period | Planned |
| [CT-05](#ct-05) | Days 2-3 | CT-02, CT-03, CT-04 | First agent and measured baseline | Planned |
| [CT-06](#ct-06) | Days 3-4 | CT-05 | Curation tested against the baseline | Planned |
| [CT-07](#ct-07) | Day 5 | CT-05, CT-06 | Public demo and release evidence | Planned |

After CT-01, the traffic, age, and device tasks can proceed independently. The first agent benchmark uses all three. Forecasting, document retrieval, and automated deployment are possible follow-on projects.

## Stage 1 - Source data and reference answers

<a id="ct-01"></a>

### CT-01 · Model the 2022 website split in Unity Catalog

As an analyst, I want each day labeled with the property it represents so that I can compare the combined site with its successors.

**Acceptance criteria**

- Record filenames, origins, hashes, coverage, and upload steps for the six CSVs in `data/README.md`. Load the two daily web feeds with explicit types and retain their source filenames.
- Verify unique source/date keys and the transition from one combined property on January 31, 2022, to two distinct properties on February 1. Query `daily_web_performance` for 1,857 combined-site days, 485 GRAMMY.com days, and 485 Recording Academy days.
- Rerun the load. Include the query and observed counts for both runs in the PR. Update the design with the table and view names actually used.

<a id="ct-02"></a>

### CT-02 · Reproduce the traffic lift on source-flagged dates

As a reader, I want to reproduce the project's headline and see exactly which days form the comparison.

**Acceptance criteria**

- Use the historical GRAMMY feed across the split. Count 13 days flagged `awards_night = 1` and 2,329 other days. Divide the two unrounded means of daily visitors.
- Put the reference query under `evals/reference/` and compare its result with Pandas from the same snapshot. Both should round to **42.904111×** at six decimals. Record the observed comparison and label the 13 dates as source-flagged event days in the metric definition.

<a id="ct-03"></a>

### CT-03 · Add site-level audience age profiles

As an audience analyst, I want to compare age distributions across properties.

**Acceptance criteria**

- Publish `audience_age_profile` with one row per property and age band. Check six distinct bands per property and shares summing to 100% per property within floating-point tolerance.
- Verify shares for ages 18-34 round to **51.50%** for GRAMMYs and **53.27%** for the Recording Academy. Record the source limitation that the profiles contain percentages without dates or individual visitor records.

<a id="ct-04"></a>

### CT-04 · Calculate GRAMMY.com device mix by reporting period

As a digital strategist, I want the device mix for a specified period to use a consistent numerator and denominator.

**Acceptance criteria**

- Publish `daily_device_traffic` and verify 515 distinct dates per device. For April 1 through June 30, 2023, verify 91 dates per device.
- Reproduce **68.16% mobile** from 973,700 mobile out of 1,428,482 total daily device visitor counts. Document that both figures use the device feeds and that summing daily counts can count the same person on multiple days.

## Stage 2 - Genie configuration and evaluation

<a id="ct-05"></a>

### CT-05 · Establish a baseline for the **Click Track** Genie agent

As the agent maintainer, I want to know what Genie can answer before adding examples or instructions.

**Acceptance criteria**

- Attach the daily web view, age profile table, and daily device table. Record the baseline settings in `genie/setup.md` so another workspace user can recreate the configuration.
- Define 8-10 cases in `evals/cases.csv`. Give each a stable ID and a reference query or written grading criteria. Include a numeric result, a question about the meaning of an event day, and a request for an age-by-device breakdown that the sources cannot supply.
- Run the suite before curation. Save the run date, data and configuration revisions, case outcomes, and observed passed/total in `evals/runs/`. Publish the score actually observed.

<a id="ct-06"></a>

### CT-06 · Clarify how Genie answers event-day traffic questions

As an analyst, I want terminology such as "awards night" to yield an answer whose wording agrees with the underlying dates.

**Acceptance criteria**

- Inspect the CT-05 answers and generated SQL. Use event-day wording as the candidate. If another case exposes a clearer issue, keep CT-06 and revise its title and scope to match that observation.
- Commit the changed instruction or teaching example, its rationale, and a rerun on the same cases and data snapshot. Record corrected, unchanged, and regressed outcomes as applicable. Test a fresh paraphrase separately and retain one representative answer.
- If the baseline already handles a candidate correctly, record that evidence. A passing answer or an unchanged suite score is a valid result.

## Stage 3 - Portfolio release

<a id="ct-07"></a>

### CT-07 · Publish the **Click Track** demo and benchmark results

As a reviewer, I want to follow one analyst question from plain language to a checked result without needing workspace access.

**Acceptance criteria**

- Link a roughly 90-second walkthrough from the README. Show the question, generated SQL, answer, and a reference check. Include a representative limitation and the dated baseline and tuned counts.
- From the README while signed out, open the public demo, reference SQL, original analysis notebook, and evaluation results. In the release PR, identify the revision demonstrated. A `v0.1.0` tag can provide a stable link.

## Traceability matrix

| Design section | Tasks that establish or verify it |
| --- | --- |
| [Data contracts](DESIGN.md#data-contracts) | CT-01, CT-03, CT-04 |
| [Metric definitions](DESIGN.md#metric-definitions) | CT-02, CT-03, CT-04 |
| [Genie configuration](DESIGN.md#genie-configuration) | CT-05, CT-06 |
| [Evaluation](DESIGN.md#evaluation) | CT-05, CT-06, CT-07 |
| [Repository structure](DESIGN.md#repository-structure) | CT-01 through CT-07 as each artifact lands |
| [Documentation maintenance](DESIGN.md#documentation-maintenance) | All tasks, with public walkthrough and links checked in CT-07 |

## Open decisions

| Question | When to resolve it | Where to capture the decision |
| --- | --- | --- |
| Which initial answer most needs curation? | After reviewing CT-05 run evidence | CT-06 title and PR, with the affected case IDs |
| Which public question best demonstrates the value and limits of the agent? | After the CT-06 rerun | The README and `docs/demo.md` in CT-07 |

Update the summary row when a task starts or lands, linking its PR when available. Update scope, dependencies, or acceptance criteria here when a decision changes the plan. In each implementation commit that changes a source, metric, behavior, or architectural choice, update the affected design section alongside the change. Keep measured outcomes in their run reports and link them from the PR.
