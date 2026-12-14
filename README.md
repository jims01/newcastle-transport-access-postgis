# Newcastle Public Transport Accessibility by Ward

Which Newcastle upon Tyne wards have the fewest bus stops per 1,000 residents, and which are furthest from a Metro station?

This project uses spatial SQL (PostgreSQL with PostGIS) to measure bus and Metro access for the 26 wards of Newcastle upon Tyne, then maps the results in QGIS. All spatial analysis is done in SQL: building points from coordinates, assigning stops to wards with `ST_Within`, and finding each ward's nearest Metro station with a nearest-neighbour search.

![Transport accessibility maps](images/transport_maps.png)

## Key findings

- **Bus stops per resident:** North Jesmond has the fewest, with 14 stops (1.3 per 1,000 residents), about half the next-lowest wards, Arthur's Hill and Gosforth (2.5 each). Monument has the most (9.7 per 1,000), followed by Callerton & Throckley (8.5).
- **Bus stops per km²:** the picture changes. Monument is still highest (45.6 per km²), but Callerton & Throckley (3.7) and Castle (3.3) are among the lowest, because they are large wards of about 21 to 24 km² with few stops spread across them. A ward can look well served per resident and poorly served per km², so both measures are mapped.
- **Metro access:** measured from the ward centre, the wards furthest from a Metro station are mainly in the west: Lemington (4.5 km, nearest station Bank Foot), Benwell & Scotswood (3.8 km), Castle (3.4 km), West Fenham and Chapel (both about 3.2 km). Monument is closest (230 m). Ten of the 26 wards contain a station.
- **Centre or edge:** the choice of measure matters most for large wards. Castle's centre is 3.4 km from a station, but its edge is about 6 m from one, and Callerton & Throckley contains three stations. For Lemington and Benwell & Scotswood the distance from the edge is smaller (3.4 km and 2.4 km) but still large, so they remain poorly served by the Metro.
- **Different measures, different wards:** no single ward is weakest on everything. North Jesmond is lowest per resident, the large western wards are lowest per km² and furthest from the Metro, and the city centre is strong on all three. Which wards count as "underserved" depends on the measure used.

## Data

| Source | Use |
|---|---|
| [NaPTAN](https://www.gov.uk/government/publications/national-public-transport-access-node-schema/the-national-public-transport-access-node-schema) (Department for Transport) | Bus stops (Tyne and Wear, area code 410) and tram/metro stops (national file, area code 940) |
| ONS ward boundaries (December 2023) | The 26 Newcastle upon Tyne wards |
| ONS Census 2021 | Usual resident population by ward |

NaPTAN snapshot downloaded: *03/12/2026*. Raw data files are not included in this repository.

## Method

1. **Clean the stop files (Python).**
   - Bus stops: kept active, on-street stops (stop type `BCT`), giving 6,207 stops. Bus-station bays and a rail station entrance were left out so that city-centre bus stations do not inflate counts.
   - Metro: the national tram/metro file was filtered to Tyne and Wear Metro station records (stop type `MET`, active), giving 60 stations. Platform records were excluded to avoid counting each station several times.
2. **Load into PostGIS.** Ward polygons were loaded with geopandas in British National Grid (EPSG:27700). Stops were loaded as plain tables and turned into points in SQL with `ST_SetSRID(ST_MakePoint(easting, northing), 27700)`, with GiST indexes on the geometry columns.
3. **Count bus stops per ward** with a `LEFT JOIN` on `ST_Within(stop, ward)`, so wards with no stops would still appear. 1,346 stops fall inside the 26 wards, and a check confirmed that no stop is matched to two wards.
4. **Nearest Metro station** per ward with a `CROSS JOIN LATERAL` and the `<->` nearest-neighbour operator, measuring from each ward's centroid (`ST_Centroid`). All centroids were checked to fall inside their wards.
5. **Combine** everything into one view, `vw_ward_access`, and map it in QGIS.

Measures in the view: `stops_per_1000`, `stops_per_km2`, `area_km2`, `metres_to_nearest_station`, `nearest_station`.

```sql
CREATE VIEW spatial_lab.vw_ward_access AS
WITH bus AS (
    SELECT w.ward_code, COUNT(b.atco_code) AS bus_stops
    FROM spatial_lab.wards w
    LEFT JOIN spatial_lab.bus_stops_raw b ON ST_Within(b.geom, w.geom)
    GROUP BY w.ward_code
)
SELECT w.ward_code, w.ward_name, w.population, w.geom, bus.bus_stops,
       ROUND((ST_Area(w.geom) / 1000000.0)::numeric, 2) AS area_km2,
       ROUND(bus.bus_stops * 1000.0 / w.population, 1) AS stops_per_1000,
       ROUND((bus.bus_stops / (ST_Area(w.geom) / 1000000.0))::numeric, 2) AS stops_per_km2,
       ROUND(m.dist::numeric) AS metres_to_nearest_station,
       m.common_name AS nearest_station
FROM spatial_lab.wards w
JOIN bus ON bus.ward_code = w.ward_code
CROSS JOIN LATERAL (
    SELECT ms.common_name,
           ST_Distance(ST_Centroid(w.geom), ms.geom) AS dist
    FROM spatial_lab.metro_stations ms
    ORDER BY ST_Centroid(w.geom) <-> ms.geom
    LIMIT 1
) m;
```

## Data quality decisions

| Issue | Decision |
|---|---|
| The Metro file covers every UK tram and metro system, not just Tyne and Wear | Filtered by stop name, then checked: matching only "Tyne and Wear" missed a station spelled "Tyne & Wear", and matching "Tyne" alone pulled in four South Tynedale Railway stops. The final filter matches both spellings in full and gives 60 stations |
| `dropna()` on the full stop table removed every row (many columns are completely empty) | Selected the needed columns first, with no blanket drop |
| The bus `Town` column has typos ("Newcatle") and gaps | Did not filter by name. All Tyne and Wear stops were kept and assigned to wards by location |
| Ward boundaries and population need to match | Used one ward file carrying both, and checked that the ward population totals 300,120 (within one person of the sum from the LSOA table in a separate project) |
| Stops sitting on a boundary could be counted twice | Checked: matches equal distinct stops (1,346 each) |

## Limitations

- **A count of stops is not access.** It ignores frequency, routes, destinations and walking distance. Stops per resident favours large, sparse wards, and stops per km² favours small, dense ones, so neither is a complete measure.
- **Distances are measured from ward centroids,** which are not where people live. For large wards (Castle, Callerton & Throckley) the figure hides big differences within the ward.
- **The bus stop file covers Tyne and Wear only,** so wards on Newcastle's northern and western edges may have stops just across the border that are not counted.
- **Population is from Census 2021,** while the stop data is more recent.
- **Quantile classes** on the maps spread wards evenly across five classes whatever the real gaps are, so read the legend values, not just the colours.
- **Not yet done:** the share of each ward within 400 m of a bus stop, which would be a closer measure of access than a stop count.

## Repository structure

```
sql/
  01_setup_and_load.sql
  02_bus_stops_per_ward.sql
  03_nearest_metro.sql
  04_vw_ward_access.sql
python/
  load_wards.ipynb
  clean_stops.ipynb
data/
  ward_access.csv
images/
  transport_maps.png
README.md
```

Database credentials are not stored in the repository. Connections use environment variables, and the QGIS project file is not committed because it can contain connection details.

## Tools

PostgreSQL / PostGIS (Supabase), SQL, Python (pandas, geopandas, SQLAlchemy), QGIS

## Author

Adebayo Ajayi · [GitHub](https://github.com/jims01) · [LinkedIn](https://linkedin.com/in/a-adebayoj)

Contains public sector information licensed under the Open Government Licence v3.0. Bus and Metro stop data from NaPTAN (Department for Transport); boundaries and population from the Office for National Statistics.
