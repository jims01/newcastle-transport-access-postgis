-- Check 1: no stop is matched to more than one ward (both should equal 1346)
SELECT COUNT(*) AS matches,
       COUNT(DISTINCT b.atco_code) AS distinct_stops
FROM spatial_lab.wards w
JOIN spatial_lab.bus_stops_raw b
  ON ST_Within( b.geom, w.geom );

-- Check 2: the final view has 26 wards and 1346 stops
SELECT COUNT(*), SUM(bus_stops) FROM spatial_lab.vw_ward_access;
