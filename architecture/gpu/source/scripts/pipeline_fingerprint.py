"""Fingerprint of the candidate simulated; only the placement seed may vary."""
from pathlib import Path
import hashlib,re
ROOT=Path(__file__).resolve().parents[1]
def fingerprint():
    h=hashlib.sha256()
    paths=[ROOT/'_GPU.qsf',ROOT/'docs/architecture_manifest.json',ROOT/'scripts/run_modelsim.py',ROOT/'scripts/pipeline_fingerprint.py',ROOT/'scripts/build_benchmark_assets.py',ROOT/'scripts/audit_benchmark.py',ROOT/'scripts/run_sta.tcl',ROOT/'scripts/run_quartus.py']
    for name in ('rtl','verification','assets','constraints','benchmark'):
        paths.extend(p for p in (ROOT/name).rglob('*') if p.is_file())
    for p in sorted(paths):
        data=p.read_bytes()
        if p.name=='_GPU.qsf':
            assignments=[l.strip() for l in data.decode('utf-8-sig').splitlines() if l.strip().startswith(('set_global_assignment ','set_instance_assignment ','set_location_assignment ')) and not re.match(r'^\s*set_global_assignment\s+-name\s+SEED\b',l,re.I)]
            partition='set_instance_assignment -name PARTITION_HIERARCHY root_partition -to | -section_id Top'
            if assignments.count(partition)==1:
                assignments=[l for l in assignments if l!=partition]+[partition]
            data=('\n'.join(assignments)+'\n').encode()
        h.update(p.relative_to(ROOT).as_posix().encode()+b'\0'+hashlib.sha256(data).digest())
    return h.hexdigest()
