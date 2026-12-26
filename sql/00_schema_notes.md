# Schema notes

Analysis tables (`races`, `results`, `lap_times`, `pit_stops`) hold 2011-2026 only. The `*_raw` copies hold all years.

| Table | One row per | Main columns | Joins to |
| --- | --- | --- | --- |
| `races` | Grand Prix (`raceId`) | `year`, `round`, `name` | `circuits` on `circuitId` |
| `circuits` | track (`circuitId`) | `name`, `location`, `country` | |
| `drivers` | driver (`driverId`) | `code`, `forename`, `surname` | |
| `results` | driver per race (`raceId`, `driverId`) | `grid`, `positionOrder`, `laps`, `constructorId` | `races`, `drivers`, `status` |
| `status` | result status (`statusId`) | `status` | |
| `lap_times` | driver per lap (`raceId`, `driverId`, `lap`) | `position`, `milliseconds` | `races`, `drivers` |
| `pit_stops` | stop (`raceId`, `driverId`, `stop`) | `lap` (the in-lap), `milliseconds` (pit-lane time) | `lap_times` on `raceId`, `driverId`, `lap` |
| `safety_cars` | deployment (no key) | `Deployed`, `Retreated`, `FullLaps` | `races` on `raceId` (matched by year and name when loading) |

Lap-level tables always join on `raceId` and `driverId` together.
