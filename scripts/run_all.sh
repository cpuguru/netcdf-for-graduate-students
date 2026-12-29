#!/bin/sh
# Run every script in the netCDF series and compare the Python and R output.
# Usage, from the scripts folder: sh run_all.sh
cd "$(dirname "$0")"
PY=../.venv/bin/python
[ -x "$PY" ] || PY=python3
mkdir -p ../output
status=0
for part in part1_first_look part2_data_model part3_conventions part4_reading_subsetting part5_grids_and_dsg part6_writing_remote; do
  "$PY" "${part}_python.py" > "../output/${part}_python.txt" 2>&1 || { echo "FAILED: ${part}_python.py"; status=1; }
  Rscript "${part}_r.R" > "../output/${part}_r.txt" 2>&1 || { echo "FAILED: ${part}_r.R"; status=1; }
  # Compare after trimming trailing blanks, which R's cat adds after the last value.
  sed 's/[[:space:]]*$//' "../output/${part}_python.txt" > ../output/.py_trim
  sed 's/[[:space:]]*$//' "../output/${part}_r.txt" > ../output/.r_trim
  if diff ../output/.py_trim ../output/.r_trim > "../output/${part}_diff.txt"; then
    echo "$part: Python and R output agree"
  else
    echo "$part: differences (see output/${part}_diff.txt)"
  fi
done
rm -f ../output/.py_trim ../output/.r_trim
exit $status
