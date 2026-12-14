-- Nearest Metro station to each ward centre (furthest first)
SELECT w.ward_name,
       ROUND( m.dist::numeric ) AS metres_to_nearest_station,
       m.common_name AS nearest_station
FROM spatial_lab.wards w
CROSS JOIN LATERAL (
    SELECT ms.common_name,
           ST_Distance( ST_Centroid(w.geom), ms.geom ) AS dist
    FROM spatial_lab.metro_stations ms
    ORDER BY ST_Centroid(w.geom) <-> ms.geom
    LIMIT 1
) m
ORDER BY metres_to_nearest_station DESC;
