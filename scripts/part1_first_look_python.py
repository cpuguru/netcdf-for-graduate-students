# Part 1: a first look inside two netCDF files (Python)
# Run from the scripts folder: python part1_first_look_python.py
from pathlib import Path
import netCDF4

DATA = Path(__file__).resolve().parent.parent / "data"

for name in ["oisst_20260601.nc", "bluehen_profile.nc"]:
    nc = netCDF4.Dataset(DATA / name)
    print(f"File: {name}")
    formats = {"NETCDF4": "netCDF-4", "NETCDF3_CLASSIC": "netCDF classic"}
    print(f"Format: {formats.get(nc.data_model, nc.data_model)}")
    dims = ", ".join(f"{d}={len(nc.dimensions[d])}" for d in nc.dimensions)
    print(f"Dimensions: {dims}")
    print(f"Variables: {', '.join(nc.variables)}")
    print(f"Conventions: {nc.getncattr('Conventions')}")
    print(f"Title: {nc.getncattr('title')}")
    print()
    nc.close()
