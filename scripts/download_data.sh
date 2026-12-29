#!/bin/sh
# Download the public data files used in the netCDF series into ../data.
# Each download stops after 60 seconds if the server does not answer.
set -e
cd "$(dirname "$0")/../data"

# 1. Blue Hen (UD-134), one profile from 21 December 2011, IOOS Glider DAC via ERDDAP.
curl -sS -L --max-time 60 -o bluehen_profile.nc \
  "https://gliders.ioos.us/erddap/tabledap/ud_134-20111221T2030-delayed.nc?time,depth,temperature,salinity,salinity_qartod_summary_flag&profile_id=1324502805"

# 2. Blue Hen, the whole December 2011 deployment, ten variables, IOOS Glider DAC via ERDDAP.
curl -sS -L --max-time 60 -o bluehen_deployment_subset.nc \
  "https://gliders.ioos.us/erddap/tabledap/ud_134-20111221T2030-delayed.nc?trajectory,profile_id,time,latitude,longitude,depth,temperature,salinity,temperature_qartod_summary_flag,salinity_qartod_summary_flag"

# 3. NOAA OISST Version 2.1, AVHRR only, daily 1/4 degree file for 1 June 2026, NCEI.
curl -sS -L --max-time 60 -o oisst_20260601.nc \
  "https://www.ncei.noaa.gov/data/sea-surface-temperature-optimum-interpolation/v2.1/access/avhrr/202606/oisst-avhrr-v02r01.20260601.nc"

# 4. Argo float 1902311, cycle 113, delayed mode profile file, Argo GDAC.
curl -sS -L --max-time 60 -o argo_D1902311_113.nc \
  "https://data-argo.ifremer.fr/dac/aoml/1902311/profiles/D1902311_113.nc"

ls -l
