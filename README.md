# F1 Undercut vs Overcut

**When does pitting before the car ahead (the undercut) gain the position, and when does staying out longer (the overcut) work better?**

I used SQL to find and score 2,176 close pit-stop battles across 316 Formula 1 races (2011 to 2026), then turned the findings into a product idea for newer fans.

**Tools:** SQL (DuckDB), CTEs, window functions. Charts made with Claude.

## Key findings

- **The undercut works more often.** It succeeded 42.2% of the time, against 26.9% for the overcut.
- **Being close matters.** Undercuts from within 1 second succeeded 58.5% of the time, falling to 25.4% from 2 to 3 seconds back.
- **The track matters.** Undercut success ranged from 68.1% at Sepang to 5.0% at Algarve, among circuits with at least 15 attempts.
- **The undercut's lead has shrunk.** Its success rate fell from 49.8% in 2011-2013 to 38.5% since 2022, while the overcut's stayed near 27%.

## Findings

### The closer the cars, the better both strategies do

![Success rate by gap](charts/gap.png)

| Gap before the stops | Undercut (attempts) | Overcut (attempts) |
| --- | --- | --- |
| 0-1 s | 58.5% (347) | 38.1% (457) |
| 1-2 s | 41.6% (459) | 21.1% (393) |
| 2-3 s | 25.4% (319) | 12.9% (201) |

### The undercut still leads, by less than it did

![Success rate by era](charts/era.png)

| Era | Undercut (attempts) | Overcut (attempts) |
| --- | --- | --- |
| 2011-2013 | 49.8% (287) | 27.4% (321) |
| 2014-2021 | 40.5% (482) | 26.4% (416) |
| 2022+ | 38.5% (356) | 27.1% (314) |

### It varies a lot by circuit

<img src="charts/circuit.png" alt="Undercut success by circuit" width="650">

Circuits with at least 15 undercut attempts:

| Rank | Highest undercut success | Lowest undercut success |
| --- | --- | --- |
| 1 | Sepang 68.1% (47) | Algarve 5.0% (20) |
| 2 | Bahrain 64.5% (76) | Red Bull Ring 20.8% (53) |
| 3 | Suzuka 55.9% (59) | Baku 26.3% (19) |

Undercut success tended to be lower where a stop costs more time, but the link was weak (correlation -0.36 across 24 circuits).

## Product idea: an "undercut threat" card

- **User and problem:** newer fans can't tell why a team pits early. Commentary explains it after the fact.
- **Feature:** a card in the F1 app that lights up when the car behind is within range, showing the historical success rate for that circuit and gap.
- **First version:** rates computed in advance and refreshed after each race. No live prediction model. Rates for a circuit and gap together need their own query and a minimum sample size.

### Success metric and guardrails

I'll judge the card by the share of newer fans who return for at least 1 of the next 2 races, because returning suggests they got useful or interesting information.

| Guardrail | Definition | Limit |
| --- | --- | --- |
| Dismiss rate | Card users who turn the card off for good | No more than 20% |
| False alarm rate | Card appearances where neither car pits within 3 laps | Set after measuring on past races |

The card won't claim to predict results. A disclaimer will explain that car performance, weather and mechanical problems also matter.

### A/B test plan

| Part | Plan |
| --- | --- |
| Who | Newer fans (0 to 1 years watching, self-reported) |
| Groups | Random half and half: one group sees the card, the other doesn't |
| Duration | 5 race weekends, then 2 more races to measure return |
| Compare | Return rate of everyone in each group |
| Ship rule | Card group at least 3 percentage points higher, with neither guardrail breached |

The card is cheap to run but should make a noticeable difference. Before launch, I'll check the current return rate and user numbers to confirm the test can detect 3 points.

## Definitions

1. **Gap:** time between two cars at the end of a lap, from each driver's running total of lap times.
2. **Battle:** on the lap before the first car pits, the two cars are in adjacent positions and the gap is 3.0 s or less.
3. **First mover / responder:** the first mover pits first; the responder pits 1 to 3 laps later. If the responder doesn't pit within 3 laps, the pair is dropped.
4. **Undercut attempt:** the first mover was the car behind. **Overcut attempt:** the first mover was the car ahead, so the car behind stayed out longer.
5. **Success:** the attacker (the car behind before the stops) is ahead at the end of the first lap after both cars have stopped.
6. **Exclusions:** lap 1 stops, pit-lane times over 60 s, cars a lap or more apart, and pairs where either car retired before both stops.
7. **Teammates:** pairs from the same team are excluded.

Segments compared: circuit, era (2011-13, 2014-21, 2022 onward) and gap bucket (0-1 s, 1-2 s, 2-3 s).

## Spot-checks

I checked three battles against official and published race information. All three matched.

- 2021 British GP, Norris vs Bottas (overcut)
- 2025 Bahrain GP, Ocon vs Doohan (undercut worked)
- 2025 Bahrain GP, Norris vs Russell (undercut failed)

## Limits

- No tyre data is used.
- Safety cars are not excluded, so some battles were decided by a safety car rather than strategy.
- Slow stops and penalties are not separated out. (At the 2021 British Grand Prix, a slow McLaren stop let Bottas pass Norris, which counts here as a successful overcut.)
- The two strategies are different situations, so the rates do not show that pitting first causes the gain.
- Small samples at some circuits; some tracks changed layout.
- Wet races are not filtered out, so some stops counted as undercuts or overcuts were actually weather-driven tyre changes.

## Data

- **Source:** [RaceData by TracingInsights](https://github.com/TracingInsights/RaceData) (Ergast-style CSVs). The files aren't stored in this repo.
- **Scope:** 330 races, 13,029 pit stops and 370,470 laps, 2011 to 2026. 316 of those races had at least one qualifying battle.

## Run it yourself

1. Install [DuckDB](https://duckdb.org) and clone this repo.
2. Download the RaceData CSVs into a `data/` folder in the repo.
3. From the repo folder, run `duckdb f1.duckdb`, then run the files in order:

```
.read sql/00_load_data.sql
.read sql/01_positions_gained.sql
.read sql/02_pit_loss.sql
.read sql/03_undercut.sql
```

The numbers here use data downloaded on November 21, 2026. RaceData is updated after each race, so a newer download will give slightly different results.

## Repo map

| File | What it does |
| --- | --- |
| [`sql/00_load_data.sql`](sql/00_load_data.sql) | Loads and filters the data |
| [`sql/00_schema_notes.md`](sql/00_schema_notes.md) | Lists the tables and how they join |
| [`sql/01_positions_gained.sql`](sql/01_positions_gained.sql) | Positions gained by circuit |
| [`sql/02_pit_loss.sql`](sql/02_pit_loss.sql) | Time lost in the pits by circuit |
| [`sql/03_undercut.sql`](sql/03_undercut.sql) | Finds the battles and calculates the results |
| [`charts/`](charts) | The three charts |
