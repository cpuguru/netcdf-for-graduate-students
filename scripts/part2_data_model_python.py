# Part 2: the netCDF data model (Python)
# Dimensions, variables, attributes, dimension order, and groups.
# Run from the scripts folder: python part2_data_model_python.py
from pathlib import Path
import netCDF4

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "data"

nc = netCDF4.Dataset(DATA / "oisst_20260601.nc")
sst = nc.variables["sst"]
print("OISST variable sst")
print("Dimensions in file order:", ", ".join(sst.dimensions))
print("Shape in Python:", sst.shape)
types = {"int16": "short", "float32": "float", "float64": "double", "int32": "int"}
print("Stored data type:", types.get(str(sst.dtype), str(sst.dtype)))
for att in ["units", "long_name", "_FillValue", "scale_factor", "add_offset"]:
    value = sst.getncattr(att)
    print(f"  {att}: {value:.2f}" if att in ("scale_factor", "add_offset") else f"  {att}: {value}")
print("Global attributes:", len(nc.ncattrs()))
nc.close()

# Groups exist only in netCDF-4 files. Make a small file with one group
# that holds a nested group, then read it back.
demo = HERE.parent / "output" / "groups_demo.nc"
demo.parent.mkdir(exist_ok=True)
with netCDF4.Dataset(demo, "w", format="NETCDF4") as g:
    g.title = "Small example with one group"
    nav = g.createGroup("nav")
    nav.createDimension("fix", 4)
    lat = nav.createVariable("latitude", "f8", ("fix",))
    lat.units = "degrees_north"
    lat[:] = [38.1, 38.2, 38.3, 38.4]
    qc = nav.createGroup("qc")
    flag = qc.createVariable("latitude_flag", "i1", ("fix",))
    flag[:] = [1, 1, 2, 1]

g = netCDF4.Dataset(demo)
print()
nav = g.groups["nav"]

def group_paths(group, prefix=""):
    """Return the path of every group, below this one, that holds variables."""
    found = []
    for name, child in group.groups.items():
        path = f"{prefix}{name}"
        if child.variables:
            found.append(path)
        found += group_paths(child, path + "/")
    return found


def variable_paths(group, prefix=""):
    """Return the path of every variable in this group and its subgroups."""
    found = [f"{prefix}{v}" for v in group.variables]
    for name, child in group.groups.items():
        found += variable_paths(child, f"{prefix}{name}/")
    return found


print("Group paths that hold variables:", ", ".join(group_paths(g)))
paths = variable_paths(g)
print("Variable paths:", ", ".join(paths))
print("nav/latitude:", ", ".join(f"{v:.1f}" for v in nav.variables["latitude"][:]))
print("nav/qc/latitude_flag:", ", ".join(str(v) for v in nav.groups["qc"].variables["latitude_flag"][:]))
g.close()

# ncdf4 in R can also create groups, by putting the group path in the name.
# Here Python writes the same small structure, so both scripts print the same check.
by_py = HERE.parent / "output" / "groups_by_python.nc"
with netCDF4.Dataset(by_py, "w", format="NETCDF4") as h:
    nav = h.createGroup("nav")
    nav.createDimension("fix", 4)
    qc = nav.createGroup("qc")
    flag = qc.createVariable("latitude_flag", "i4", ("fix",))
    flag[:] = [1, 1, 2, 1]
with netCDF4.Dataset(by_py) as h:
    print()
    print("Group created by this script")
    print("  variable paths:", ", ".join(variable_paths(h)))
    print("  nav/qc/latitude_flag:", ", ".join(str(v) for v in h["nav/qc/latitude_flag"][:]))
