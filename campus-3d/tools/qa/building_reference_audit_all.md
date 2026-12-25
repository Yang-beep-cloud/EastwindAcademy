# USTC building reference audit

Source reference [map.ustc.edu.cn](https://map.ustc.edu.cn/)

The audit covers 218 runtime buildings and 371 traced parts.
The source-review queue still contains 89 records that require a human visual decision.

| Campus | Buildings | Parts | Native assets | Registered | Queue | Covered | Unresolved | Issues |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| east | 95 | 152 | 96 | 49 | 10 | 1 | 9 | 0 |
| middle | 14 | 23 | 15 | 0 | 7 | 7 | 0 | 0 |
| west | 36 | 71 | 37 | 5 | 44 | 23 | 21 | 0 |
| north | 25 | 35 | 26 | 5 | 0 | 0 | 0 | 0 |
| south | 28 | 39 | 29 | 4 | 28 | 22 | 6 | 0 |
| hightech | 20 | 51 | 21 | 4 | 0 | 0 | 0 | 0 |

The queue is intentionally reported instead of being silently relabelled. Runtime collision and count tests cannot establish façade fidelity.

See `building_reference_audit_all.json` for the per-building records.
