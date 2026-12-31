# netCDF for graduate students: companion scripts and data

These are the companion scripts and data files for my OceanBytes series on netCDF (seven parts plus an exercises post), written for graduate students in oceanography and related fields. Each part has a Python script, which uses the netCDF4 package, and an R script, which uses ncdf4, so you can compare the two languages line by line.

## Folder layout

    netcdf_for_graduate_students/
      README.md
      scripts/    the companion scripts, the download scripts, and run_all.sh
      exercises/  Python and R solutions to the 14 exercises
      data/       the four original data files and seven daily OISST files
      output/     files written by the scripts, including groups_demo.nc

Keep this layout. Start R or Python in the scripts folder, or in the exercises folder for the exercise solutions. The examples look for the data in ../data, which means "go up one folder, then into data", and they write files to ../output.

## Install

In R, run install.packages("ncdf4"). In Python, run pip install netCDF4 numpy matplotlib, or use conda if that is how you manage Python. The optional scripts also use xarray in Python and tidync in R.

## Run

From the scripts folder:

    python part1_first_look_python.py
    Rscript part1_first_look_r.R

To run every main script and compare the Python and R output:

    sh run_all.sh

To run Part 7, from the scripts folder:

    python part7_combining_files_python.py
    Rscript part7_combining_files_r.R

To run the exercise solutions, from the exercises folder:

    python exercises_python.py
    Rscript exercises_r.R

run_all.sh runs Parts 1 to 7 and then the exercise solutions. It uses python3 if it is on your path. The download script and run_all.sh are shell scripts. On Windows, run them from Git Bash.

Run part2_data_model_python.py before part2_data_model_r.R if output/groups_demo.nc is missing. The package includes that file, and the Python script writes it again.

The Part 2 R example in the post reads ../output/groups_demo.nc. That file is included, so you can run the R example on its own. The Python example in the post writes the same file.

## Data files

All data files are included in data/. The four files below are used in Parts 1 to 6. To download fresh copies, run sh download_data.sh from the scripts folder. It saves each file under the name the scripts expect. The direct addresses are:

1. Blue Hen profile, IOOS Glider DAC:
   https://gliders.ioos.us/erddap/tabledap/ud_134-20111221T2030-delayed.nc?time,depth,temperature,salinity,salinity_qartod_summary_flag&profile_id=1324502805
   Save as bluehen_profile.nc.
2. Blue Hen deployment, IOOS Glider DAC:
   https://gliders.ioos.us/erddap/tabledap/ud_134-20111221T2030-delayed.nc?trajectory,profile_id,time,latitude,longitude,depth,temperature,salinity,temperature_qartod_summary_flag,salinity_qartod_summary_flag
   Save as bluehen_deployment_subset.nc.
3. NOAA OISST Version 2.1, AVHRR only, 1 June 2026:
   https://www.ncei.noaa.gov/data/sea-surface-temperature-optimum-interpolation/v2.1/access/avhrr/202606/oisst-avhrr-v02r01.20260601.nc
   Save as oisst_20260601.nc.
4. Argo float 1902311, cycle 113, delayed mode:
   https://data-argo.ifremer.fr/dac/aoml/1902311/profiles/D1902311_113.nc
   Save as argo_D1902311_113.nc.

Part 7 and the Part 7 exercises also use seven daily NOAA OISST Version 2.1 files for 1 to 7 June 2026. These are included under their original names:

- data/oisst-avhrr-v02r01.20260601.nc
- data/oisst-avhrr-v02r01.20260602.nc
- data/oisst-avhrr-v02r01.20260603.nc
- data/oisst-avhrr-v02r01.20260604.nc
- data/oisst-avhrr-v02r01.20260605.nc
- data/oisst-avhrr-v02r01.20260606.nc
- data/oisst-avhrr-v02r01.20260607.nc

To download fresh copies of that week, run sh download_week.sh from the scripts folder. It uses the same NCEI address as the 1 June file above, changing only the date. The file data/oisst-avhrr-v02r01.20260601.nc is identical to the original data/oisst_20260601.nc, which stays in place for the earlier parts.

The IOOS files record the download time in their history attribute, so a new download can differ in that attribute while the data values stay the same.

## Scripts

| File | What it does |
|---|---|
| download_data.sh | Downloads the four data files into ../data. |
| part1_first_look_python.py, part1_first_look_r.R | Lists the format, dimensions, variables, conventions, and title of the OISST and Blue Hen profile files. |
| part2_data_model_python.py, part2_data_model_r.R | Shows the dimensions, shape, type, and attributes of OISST sst, and reads and creates groups. |
| part3_conventions_python.py, part3_conventions_r.R | Decodes time, unpacks packed sst, counts fill values, reads flag meanings, and shows the reversed valid range on Blue Hen salinity. |
| part4_reading_subsetting_python.py, part4_reading_subsetting_r.R | Filters the Blue Hen profile by fill values, flags, and depth, and subsets OISST to 30 to 45 N and 280 to 300 E. |
| part4_plots_python.py, part4_plots_r.R | Draws the Blue Hen salinity profile and a map of the OISST subset, and saves them as PNG files in ../output. |
| part5_grids_and_dsg_python.py, part5_grids_and_dsg_r.R | Computes unweighted and cosine weighted OISST means, splits the Blue Hen deployment into profiles, and reads the two Argo profiles. |
| part6_writing_remote_python.py, part6_writing_remote_r.R | Writes documented subsets, compares file sizes, downloads one Blue Hen profile from the IOOS Glider DAC ERDDAP, and reads the deployment in blocks. |
| download_week.sh | Downloads the seven daily OISST files for 1 to 7 June 2026 into ../data. |
| part7_combining_files_python.py, part7_combining_files_r.R | Checks and combines the seven daily OISST files, computes daily and weekly means, and writes a combined file. |
| exercises/exercises_python.py, exercises/exercises_r.R (relative to the repository root) | Solutions to the 14 exercises, two for each of the seven parts. |
| optional_xarray_tidync_python.py, optional_xarray_tidync_r.R | The same OISST subset with xarray and tidync. |
| run_all.sh | Runs the fourteen main scripts for Parts 1 to 7 and the two exercise scripts, saves their output in ../output, and compares Python with R. |

## Data sources and acknowledgments

- Argo. Argo asks users to acknowledge the data with this sentence: "These data were collected and made freely available by the International Argo Program and the national programs that contribute to it. (https://argo.ucsd.edu, https://www.ocean-ops.org). The Argo Program is part of the Global Ocean Observing System." Argo also gives the DOI 10.17882/42182. If you use a monthly snapshot of the Argo data, add its key to the DOI so that others can find the same version. See https://argo.ucsd.edu/data/acknowledging-argo/.
- OISST. The NCEI metadata record gives this dataset citation: "Huang, Boyin; Liu, Chunying; Banzon, Viva F.; Freeman, Eric; Graham, Garrett; Hankins, William; Smith, Thomas M.; Zhang, Huai-Min. (2020): NOAA 0.25-degree Daily Optimum Interpolation Sea Surface Temperature (OISST), Version 2.1. [indicate subset used]. NOAA National Centers for Environmental Information. https://doi.org/10.25921/RE9P-PT57. Accessed [date]." The OISST product page says to cite the dataset with the paper Huang, B., C. Liu, V. Banzon, E. Freeman, G. Graham, B. Hankins, T. Smith, and H.-M. Zhang, 2020, Improvements of the Daily Optimum Interpolation Sea Surface Temperature (DOISST) Version 2.1, Journal of Climate, 34, 2923-2939, doi:10.1175/JCLI-D-20-0166.1. Replace the words in brackets with the subset you used and the date you downloaded it.
- Blue Hen. The IOOS Glider DAC record for this deployment gives the acknowledgment "This deployment is supported by the National Science Foundation", lists the University of Delaware as the institution, and names the Rutgers Center for Ocean Observing Leadership Glider Data Team as the creator. The file license says the data may be redistributed and used without restriction.

## Versions tested

- Python 3.13.5 with netCDF4 1.7.6, numpy 2.6.0, xarray 2026.12.0, and matplotlib 3.11.2.
- R 4.5.0 with ncdf4 1.23, and tidync 0.5.0 for the optional script.
