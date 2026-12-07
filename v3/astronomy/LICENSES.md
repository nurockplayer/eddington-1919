# Astronomy data and provenance

## Stars and solar ephemeris

- `data/hyades_1919.json` extracts numerical facts and identifiers from NASA/GSFC
  HEASARC's Hipparcos Main Catalog, originally ESA SP-1200 (1997). NASA's dataset
  record gives the U.S. government works license. Each row has its HIP identifier
  and Henry Draper number. The selected source fields are `ra_deg`, `dec_deg`,
  `pm_ra`, `pm_dec`, `vmag`, `bv_color` and `spect_type`.
  [NASA dataset and license](https://data.nasa.gov/dataset/hipparcos-main-catalog) ·
  [HEASARC field definitions](https://heasarc.gsfc.nasa.gov/W3Browse/star-catalog/hipparcos.html)
- BD +20° 741 (HD 27533) uses NASA/GSFC HEASARC's public-domain Tycho-2 data
  (TYC 1276-360-1). Its approximate Johnson photometry is obtained via
  V = Vᵀ − 0.09(Bᵀ − Vᵀ) and B−V = 0.85(Bᵀ − Vᵀ). SIMBAD supplies the
  catalogue cross-identification and the F8 classification.
  [NASA dataset](https://catalog.data.gov/dataset/tycho-2-catalog-of-the-2-5-million-brightest-stars) ·
  [Tycho transformation](https://hipparcos-tools.cosmos.esa.int/pstex/sect2_02.pdf) ·
  [SIMBAD HD 27533](https://simbad.harvard.edu/simbad/sim-id?Ident=HD%2027533)
- Star coordinates use ICRS axes and are propagated with linear proper motion from
  J1991.25 (Hipparcos) or J2000.0 (Tycho-2) to 1919-05-29 14:15 UTC. The RA
  component is divided by cos(declination). The positions omit observer parallax,
  annual aberration and refraction. Color temperatures are approximate black-body
  estimates from Johnson B−V using Ballesteros (2012), equation 14.
  [Temperature relation](https://arxiv.org/abs/1201.1809)
- The public NASA/JPL Horizons geocentric Sun ephemeris uses target 10, center
  500@399, 1919-05-29 14:15 UT (historical UT1), quantities 1, 2 and 13, and
  degrees. `ra_deg` and `dec_deg` are astrometric ICRF coordinates for
  projection with the stars. The separate `apparent_*` values are of date and
  give RA 4h 21m 18.536s, Dec +21° 30′ 42.361″. The angular radius is half
  the ephemeris diameter.
  [Horizons API](https://ssd-api.jpl.nasa.gov/doc/horizons.html)

## Eclipse plates and physics

- Plate numbers and historical designations come from Table I in Dyson,
  Eddington and Davidson (1920), a public-domain report. κ¹ Tauri and 65 Tauri
  identify the same star (plate star 4). The projection presets use the brief's
  nominal 11 ft and 19 ft. For the paper's 3.43 m astrographic focal length, pass
  3430 mm to the same projection helper. The projection yields east and north
  coordinates before any optical inversion. Drum conversion takes the caller's
  angular calibration per division. For example, the paper's 6.25″ per screw
  revolution for the Cortie plates gives 0.0625″ per division on a 100-mark drum.
  [Expedition report, pp. 293 and 302](https://w.astro.berkeley.edu/~kalas/labs/documents/dyson1920.pdf)
- `data/eclipse_plate_readings.json` starts with the published reduced limb
  values. It averages the comparisons for each Príncipe plate and applies the
  report's −0.04″ correction, then uses equal effective weights calibrated to
  the reported ±0.30″ probable error, which includes shared scale uncertainty.
  The Sobral 4-inch declination estimate has twice the RA weight, calibrated to
  the published ±0.12″ probable error. For the Sobral astrograph, Dyson's
  contemporary MNRAS account gives ±0.30″ internal probable error for the 0.93″
  estimate. Focus and plate-scale systematics motivate reducing its weight in
  the combined estimate. These effective input variances reproduce the published
  uncertainties in a Gaussian simulation of already reduced readings.
  [Expedition report, pp. 312 and 327–331](https://w.astro.berkeley.edu/~kalas/labs/documents/dyson1920.pdf) ·
  [Dyson's MNRAS report, p. 415](https://academic.oup.com/mnras/article-pdf/80/4/405/3978625/mnras80-0405.pdf#page=11)
- The limb constants come from the brief. Their ratio is 2.0 to one decimal
  place. The Mercury model integrates the constant 42.98″ per Julian century
  anomalous GR rate and rotates an ellipse of eccentricity 0.2056 about its
  solar focus.
  [NASA Mercury fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/mercuryfact.html) ·
  [GR perihelion derivation](https://sites.science.oregonstate.edu/coursewikis/GGR/_export/xhtml/book/content/mercury.html)
