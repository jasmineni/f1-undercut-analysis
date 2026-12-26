-- sql/03_undercut.sql
-- Phase 3: undercut vs overcut battles, 2011 onward.
-- Builds the temp table `outcomes`: one row per battle.
-- Run 02_pit_loss.sql first: the last two queries use its pit_loss table.

CREATE OR REPLACE TEMP TABLE outcomes AS
WITH running AS (
    -- one row per driver per lap
    SELECT raceId, driverId, lap, position, milliseconds,
           SUM(milliseconds) OVER (PARTITION BY raceId, driverId ORDER BY lap) AS cum_ms
    FROM lap_times
),
first_movers AS (
    -- one row per pit stop (lap 1 and lane time over 60 s excluded)
    SELECT raceId, driverId, lap AS pit_lap, milliseconds AS lane_ms
    FROM pit_stops
    WHERE lap > 1
      AND milliseconds <= 60000
),
battles AS (
    -- one row per stop per neighbouring car within 3 s (up to 2 per stop)
    SELECT fm.raceId,
           fm.driverId  AS mover_id,
           r.driverId   AS rival_id,
           fm.pit_lap,
           m.position   AS mover_pos,
           r.position   AS rival_pos,
           ABS(r.cum_ms - m.cum_ms) AS gap_ms
    FROM first_movers fm
    JOIN running m ON fm.raceId = m.raceId
                  AND fm.driverId = m.driverId
                  AND m.lap = fm.pit_lap - 1
    JOIN running r ON r.position IN (m.position - 1, m.position + 1)
                  AND r.raceId = m.raceId
                  AND r.lap = m.lap
                  AND r.driverId <> m.driverId
    WHERE ABS(r.cum_ms - m.cum_ms) <= 3000
),
candidates AS (
    -- one row per rival stop in the 3 laps after the mover's stop
    SELECT b.*,
           rs.lap AS rival_pit_lap,
           ROW_NUMBER() OVER (
               PARTITION BY b.raceId, b.mover_id, b.pit_lap, b.rival_id
               ORDER BY rs.lap
           ) AS rn
    FROM battles b
    JOIN pit_stops rs ON rs.raceId = b.raceId
                     AND rs.driverId = b.rival_id
                     AND rs.lap BETWEEN b.pit_lap + 1 AND b.pit_lap + 3
                     AND rs.milliseconds <= 60000
),
responses AS (
    -- keep the rival's earliest stop inside the window
    SELECT * FROM candidates WHERE rn = 1
)
SELECT x.raceId, x.mover_id, x.rival_id, x.pit_lap, x.rival_pit_lap, x.gap_ms,
       CASE WHEN x.mover_pos > x.rival_pos THEN 'undercut' ELSE 'overcut' END AS strategy,
       CASE
           WHEN x.mover_pos > x.rival_pos THEN
               CASE WHEN mp.position < rp.position THEN 1 ELSE 0 END
           ELSE
               CASE WHEN rp.position < mp.position THEN 1 ELSE 0 END
       END AS success
FROM responses x
JOIN running mp ON mp.raceId = x.raceId
               AND mp.driverId = x.mover_id
               AND mp.lap = x.rival_pit_lap + 1
JOIN running rp ON rp.raceId = x.raceId
               AND rp.driverId = x.rival_id
               AND rp.lap = x.rival_pit_lap + 1
JOIN results rm ON rm.raceId = x.raceId AND rm.driverId = x.mover_id
JOIN results rr ON rr.raceId = x.raceId AND rr.driverId = x.rival_id
WHERE rm.constructorId <> rr.constructorId;               

SELECT strategy, COUNT(*) AS attempts, AVG(success) AS success_rate
FROM outcomes
GROUP BY strategy;

-- Success by gap before the stops (one row per strategy and gap bucket)
SELECT strategy,
       CASE
           WHEN gap_ms <= 1000 THEN '0-1 s'
           WHEN gap_ms <= 2000 THEN '1-2 s'
           ELSE '2-3 s'
       END AS gap_bucket,
       COUNT(*)     AS attempts,
       AVG(success) AS success_rate
FROM outcomes
GROUP BY strategy, gap_bucket
ORDER BY strategy, gap_bucket;

-- Success by era (one row per strategy and era)
SELECT o.strategy,
       CASE
           WHEN ra.year <= 2013 THEN '2011-2013'
           WHEN ra.year <= 2021 THEN '2014-2021' 
           ELSE '2022+'
       END AS era,
       COUNT(*)       AS attempts,
       AVG(o.success) AS success_rate
FROM outcomes o
JOIN races ra ON o.raceId = ra.raceId
GROUP BY o.strategy, era
ORDER BY o.strategy, era;

-- Undercut success by circuit (at least 15 attempts)
CREATE OR REPLACE TEMP TABLE circuit_rates AS
SELECT c.circuitId    AS circuit_id,
       c.name         AS circuit,
       COUNT(*)       AS attempts,
       AVG(o.success) AS success_rate
FROM outcomes o
JOIN races ra   ON o.raceId = ra.raceId
JOIN circuits c ON ra.circuitId = c.circuitId
WHERE o.strategy = 'undercut'
GROUP BY c.circuitId, c.name
HAVING COUNT(*) >= 15;

SELECT r.circuit, r.attempts, r.success_rate, p.pit_loss_s
FROM circuit_rates r
JOIN pit_loss p ON r.circuit_id = p.circuit_id
ORDER BY r.success_rate DESC;

-- Does a more expensive stop go with fewer successful undercuts?
SELECT CORR(p.pit_loss_s, r.success_rate) AS correlation,
       COUNT(*) AS circuits
FROM circuit_rates r
JOIN pit_loss p ON r.circuit_id = p.circuit_id;