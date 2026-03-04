import duckdb
from pathlib import Path

# "project_root" = folder containing this script file
project_root = Path(__file__).resolve().parent

db_path = project_root / "warehouse" / "desynpuf.duckdb"
data_dir = project_root / "data" / "raw" / "desynpuf" / "sample_1" / "extracted"

files = {
    "beneficiary_summary_2008": data_dir /
"DE1_0_2008_Beneficiary_Summary_File_Sample_1.csv",
    "beneficiary_summary_2009": data_dir /
"DE1_0_2009_Beneficiary_Summary_File_Sample_1.csv",
    "beneficiary_summary_2010": data_dir /
"DE1_0_2010_Beneficiary_Summary_File_Sample_1.csv",
    "inpatient_claims_2008_2010": data_dir /
"DE1_0_2008_to_2010_Inpatient_Claims_Sample_1.csv",
    "outpatient_claims_2008_2010": data_dir /
"DE1_0_2008_to_2010_Outpatient_Claims_Sample_1.csv",
    "carrier_claims_a_2008_2010": data_dir /
"DE1_0_2008_to_2010_Carrier_Claims_Sample_1A.csv",
    "carrier_claims_b_2008_2010": data_dir /
"DE1_0_2008_to_2010_Carrier_Claims_Sample_1B.csv",
    "pde_2008_2010": data_dir /
"DE1_0_2008_to_2010_Prescription_Drug_Events_Sample_1.csv",
}

con = duckdb.connect(str(db_path))
con.execute("create schema if not exists raw;")

for table, path in files.items():
    if not path.exists():
        raise FileNotFoundError(path)
    print(f"Loading raw.{table} from {path.name} ...")
    con.execute(f"drop table if exists raw.{table};")
    con.execute(
        f"""
        create table raw.{table} as
        select * from read_csv_auto('{path.as_posix()}', header=true, all_varchar=true)
        """
    )
    n = con.execute(f"select count(*) from raw.{table}").fetchone()[0]
    print(f"  rows: {n:,}")

print("Done.")
con.close()