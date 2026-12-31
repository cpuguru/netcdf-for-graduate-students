#!/bin/sh
# Download the NOAA OISST Version 2.1 daily files, AVHRR only, for 1 to 7 June 2026,
# used in Part 7, into ../data. Each download stops after 60 seconds if the server does not answer.
# The file for 1 June is the same as oisst_20260601.nc from the earlier parts.
set -e
cd "$(dirname "$0")/../data"
for day in 01 02 03 04 05 06 07; do
  curl -sS -L --max-time 60 -o "oisst-avhrr-v02r01.202606${day}.nc" \
    "https://www.ncei.noaa.gov/data/sea-surface-temperature-optimum-interpolation/v2.1/access/avhrr/202606/oisst-avhrr-v02r01.202606${day}.nc"
done
ls -l oisst-avhrr-v02r01.2026060*.nc
