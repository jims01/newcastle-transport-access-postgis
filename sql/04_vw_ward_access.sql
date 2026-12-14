-- Combined ward view: bus stops per 1,000 residents, per km², and distance to the nearest Metro station
CREATE VIEW spatial_lab.vw_ward_access AS
WITH bus AS (
    SELECT w.ward_code,
           COUNT(b.atco_code) AS bus_stops
    FROM spatial_lab.wards w
    LEFT JOIN spatial_lab.bus_stops_raw b
      ON ST_Within( b.geom, w.geom )
    GROUP BY w.ward_code
)
SELECT w.ward_code, w.ward_name, w.population, w.geom,
       bus.bus_stops,
       ROUND( (ST_Area(w.geom) / 1000000.0)::numeric, 2 ) AS area_km2,
       ROUND( bus.bus_stops * 1000.0 / w.population, 1 ) AS stops_per_1000,
       ROUND((bus.bus_stops) / (ST_Area(w.geom) / 1000000.0)::numeric, 2) AS stops_per_km2,
       ROUND( m.dist::numeric ) AS metres_to_nearest_station,
       m.common_name AS nearest_station
FROM spatial_lab.wards w
JOIN bus ON bus.ward_code = w.ward_code
CROSS JOIN LATERAL (
    SELECT ms.common_name,
           ST_Distance( ST_Centroid(w.geom), ms.geom ) AS dist
    FROM spatial_lab.metro_stations ms
    ORDER BY ST_Centroid(w.geom) <-> ms.geom
    LIMIT 1
) m;
