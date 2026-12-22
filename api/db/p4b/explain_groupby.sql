-- E3: satu query untuk 30 hari sekaligus (sama dengan _summary_groupby di measurements.py)
EXPLAIN ANALYZE
SELECT (date_trunc('day', now())::date - date_trunc('day', measured_at)::date) AS day_offset,
       avg(ph), max(turbidity_ntu), count(*)
FROM measurements
WHERE station_id = 'S-001'
  AND measured_at >= date_trunc('day', now()) - make_interval(days => 29)
  AND measured_at <  date_trunc('day', now()) + interval '1 day'
GROUP BY 1;
