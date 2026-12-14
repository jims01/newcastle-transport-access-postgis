ALTER TABLE spatial_lab.bus_stops_raw
  ADD COLUMN geom geometry(Point, 27700);

UPDATE spatial_lab.bus_stops_raw
SET geom = ST_SetSRID( ST_MakePoint(easting, northing), 27700 );

CREATE INDEX bus_stops_raw_geom_idx
  ON spatial_lab.bus_stops_raw USING GIST (geom);


ALTER TABLE spatial_lab.metro_stations
  ADD COLUMN geom geometry(Point, 27700);

UPDATE spatial_lab.metro_stations
SET geom = ST_SetSRID( ST_MakePoint(easting, northing), 27700 );

CREATE INDEX metro_stations_geom_idx
  ON spatial_lab.metro_stations USING GIST (geom);
