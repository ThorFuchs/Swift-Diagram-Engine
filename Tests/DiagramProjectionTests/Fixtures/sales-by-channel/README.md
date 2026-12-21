Synthetic measurement: units sold in three cities through two disjoint
channels in the same period. The values are additive. The rows are
deliberately in a different order than `context.json` declares.

| File | Change against `data.json` |
| --- | --- |
| `duplicate.json` | Berlin / Direkt appears twice (rows 0 and 6) |
| `gap.json` | München / Partner has no row |
| `unexpected.json` | Bonn instead of Berlin in row 0 |
| `negative.json` | Berlin / Direkt is -5 |
| `null.json` | Berlin / Direkt is null |
| `precision.json` | Berlin / Direkt is 9007199254740993, which has no exact Double |
| `no-unit.json` | context without `unit` |
| `bad-width.json` | parameters with width 0 |
