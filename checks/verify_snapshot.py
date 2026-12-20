"""Recompute CT-02 through CT-04 directly from the six pinned CSVs.

Paste the entire file into one serverless Python notebook cell. For a local run
set CLICK_TRACK_DATA to the directory containing the six original filenames.
This reads only the listed files. Use CT-01 B1/B2 to detect extra files.
"""
import hashlib
import os
from io import BytesIO
from pathlib import Path

import pandas as pd

root = Path(os.environ.get("CLICK_TRACK_DATA", "/Volumes/workspace/grammys_case/landing"))
# SHA-256 manifest from sql/01_site_periods.sql. Parse the exact bytes checked.
hashes = {
    "desktop_users.csv": "58dac5ecccda1dcb69a93636c5fca86aae60eef46ad8f023ea2e093ef192e055",
    "grammy_live_web_analytics.csv": "f0b9d75ad530db8550d46cd38fd39e2324a730f4cfc55afc84136a93b0643aa7",
    "grammys_age_demographics.csv": "d9f0b6bd7d6142f3a2f4e3ba24ba588360be99056f5f3b2326926e8065095cd3",
    "mobile_users.csv": "b156fe82d0b40ee5b92238e19ce210ba6ffbdf72fc7336a87ee7a8680e9448f7",
    "ra_live_web_analytics.csv": "3bedeb64c51e52f0ea4e24d517ec085459a17cefdef38b549db2277a0a1ec9dd",
    "tra_age_demographics.csv": "9c9713ea60bc2c72e5e25d8e09c2c5f46a548bfb91c707f8fb502b5bcec28059",
}


def check(ok, message):
    if not ok:
        raise ValueError(message)


def check_dates(frame, start, end, label):
    actual = pd.DatetimeIndex(frame["date"]).sort_values()
    check(actual.equals(pd.date_range(start, end)), f"{label} has missing or duplicate dates")
    print(f"{label} | {len(actual)} dates | {start} to {end}")


data = {}
for name, expected in hashes.items():
    raw = (root / name).read_bytes()
    check(hashlib.sha256(raw).hexdigest() == expected, f"SHA-256 mismatch for {name}")
    frame = pd.read_csv(BytesIO(raw))
    check(not frame.isna().any().any(), f"Missing values in {name}")
    if "date" in frame:
        frame["date"] = pd.to_datetime(frame["date"], format="%Y-%m-%d")
    data[name] = frame
print(f"SHA-256 matches: {len(data)}/6 | pandas {pd.__version__}")

# CT-02. The historical feed includes both periods. Some flags mark nominations.
print("\nCT-02 | Traffic on source-flagged event days")
grammy = data["grammy_live_web_analytics.csv"]
academy = data["ra_live_web_analytics.csv"]
check_dates(grammy, "2017-01-01", "2023-05-31", "Historical GRAMMY")
groups = grammy.groupby("awards_night")["visitors"]
check(groups.size().to_dict() == {0: 2329, 1: 13}, "Check event flags")
means = groups.mean()
lift = means[1] / means[0]
print(groups.agg(["size", "sum", "mean"]).to_string(float_format="{:.6f}".format))
print("Flagged dates:", ", ".join(grammy.loc[grammy.awards_night == 1, "date"]
                                  .sort_values().dt.strftime("%Y-%m-%d")))
print(f"Ratio of unrounded means: {lift:.6f}x")
check(round(lift, 6) == 42.904111, "Unexpected visitor ratio")

print("\nCT-02 | Bounce %, mean daily duration (s), daily mean pages/session, period pages/session")
periods = [
    ("combined_pre_split", grammy[grammy.date < "2022-02-01"],
     "2017-01-01", "2022-01-31", (41.58, 102.85, 1.5891, 1.8606)),
    ("grammy_post_split", grammy[grammy.date >= "2022-02-01"],
     "2022-02-01", "2023-05-31", (40.16, 82.99, 2.1383, 2.2533)),
    ("ra_post_split", academy, "2022-02-01", "2023-05-31", (33.67, 128.50, 2.7834, 2.7793)),
]
for label, frame, start, end, expected in periods:
    check_dates(frame, start, end, label)
    check(frame.sessions.gt(0).all(), f"Nonpositive session count in {label}")
    bounce = 100 * frame.bounced_sessions.sum() / frame.sessions.sum()
    duration = frame.avg_session_duration_secs.mean()
    daily = (frame.pageviews / frame.sessions).mean()
    period = frame.pageviews.sum() / frame.sessions.sum()
    print(f"  {bounce:.2f} | {duration:.2f} | {daily:.4f} | {period:.4f}")
    actual = (round(bounce, 2), round(duration, 2), round(daily, 4), round(period, 4))
    check(actual == expected, f"Unexpected engagement results for {label}")

# CT-03. Shares are percentages on a 0–100 scale. No date filter applies.
print("\nCT-03 | Undated age profiles")
profiles = {}
for site, filename, expected in [
    ("GRAMMY.com", "grammys_age_demographics.csv", 51.50),
    ("RecordingAcademy.com", "tra_age_demographics.csv", 53.27),
]:
    shares = data[filename].set_index("age_group", verify_integrity=True)["pct_visitors"]
    check(set(shares.index) == {"18-24", "25-34", "35-44", "45-54", "55-64", "65+"}, site)
    check(shares.between(0, 100).all() and abs(shares.sum() - 100) < 1e-6, site)
    young = shares.loc[["18-24", "25-34"]].sum()
    print(f"{site} | {len(shares)} bands | total {shares.sum():.6f}% | ages 18-34 {young:.2f}%")
    check(round(young, 2) == expected, f"Unexpected age share for {site}")
    profiles[site] = shares
gap = profiles["RecordingAcademy.com"] - profiles["GRAMMY.com"]
band = gap.abs().idxmax()
print(f"Largest gap | {band} | RecordingAcademy.com minus GRAMMY.com {gap[band]:+.6f} pp")
check(band == "25-34" and round(gap[band], 2) == 2.03, "Unexpected age gap")

# CT-04. Daily counts can include repeat visitors. Use only the two device feeds.
print("\nCT-04 | GRAMMY.com device counts")
counts = {}
for device in ["mobile", "desktop"]:
    frame = data[f"{device}_users.csv"]
    check(frame.segment.eq(device.title() + " Traffic").all(), f"Check {device} segment")
    check_dates(frame, "2022-02-01", "2023-06-30", device)
    q2 = frame[frame.date.between("2023-04-01", "2023-06-30")]
    check_dates(q2, "2023-04-01", "2023-06-30", f"{device} Q2")
    counts[device] = int(q2.visitors.sum())
    print(f"  {device} count {counts[device]:,}")
check(counts == {"mobile": 973700, "desktop": 454782}, "Unexpected device counts")
total = sum(counts.values())
share = 100 * counts["mobile"] / total
print(f"Mobile: {counts['mobile']:,} / {total:,} = {share:.2f}%")
check(total == 1428482 and round(share, 2) == 68.16, "Unexpected device share")
print("\nPandas checks passed. Compare these references with the Databricks SQL results.")