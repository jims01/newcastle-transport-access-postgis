
-- Bus stops per ward and per 1,000 residents (fewest first)
SELECT w.ward_code, w.ward_name, w.population,
       COUNT(b.atco_code) AS bus_stops,
       ROUND( COUNT(b.atco_code) * 1000.0 / w.population, 1 ) AS stops_per_1000
FROM spatial_lab.wards w
LEFT JOIN spatial_lab.bus_stops_raw b
  ON st_within( b.geom, w.geom )
GROUP BY w.ward_code, w.ward_name, w.population
ORDER BY stops_per_1000;
