"""Verifica a distribuição congelada sem alterar arquivos."""
from pathlib import Path
import hashlib, sys
root = Path(__file__).resolve().parent
bad = []
count = 0
for line in (root / 'SHA256SUMS.txt').read_text(encoding='utf-8').splitlines():
    if not line: continue
    expected, rel = line.split('  ', 1)
    p = root / rel
    if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest() != expected:
        bad.append(rel)
    count += 1
if bad:
    print('FALHA:', *bad, sep='\n')
    sys.exit(1)
print(f'PASS: {count} arquivos conferidos por SHA-256.')
