#!/usr/bin/env python3
import hashlib
import json
import pathlib
import struct
import sys

root = pathlib.Path(__file__).resolve().parent.parent
sources = [
    root / 'assets/artwork/milestones/forest/catalog.json',
    root / 'lib/features/milestones/presentation/forest_catalog.dart',
    root / 'lib/features/milestones/presentation/forest_geometry.dart',
    root / 'lib/core/forest_template_archive.dart',
    root / 'scripts/generate_forest_templates_test.dart',
]
digest = hashlib.sha256()
for path in sources:
    digest.update(path.read_bytes())
fingerprint = digest.hexdigest()
if '--fingerprint' in sys.argv:
    print(fingerprint)
    sys.exit(0)
catalog = json.loads(sources[0].read_text())
artworks = {art['id'] for art in catalog['tiles'] + catalog['stations']}
directory = root / 'assets/artwork/milestones/forest/templates'
files = {p.stem: p for p in directory.glob('*.r04')}
if set(files) != artworks:
    sys.exit('Forest template artwork set is stale; run scripts/generate_forest_templates.sh')
count = 0
for artwork, path in files.items():
    data = path.read_bytes()
    header_size = struct.unpack_from('<I', data)[0]
    header = json.loads(data[4:4 + header_size])
    entries = header.get('entries', {})
    if (header.get('version') != 2 or header.get('fingerprint') != fingerprint or
            not entries or any(not key.startswith(artwork + '|') for key in entries)):
        sys.exit(f'Forest template {artwork} is stale; run scripts/generate_forest_templates.sh')
    count += len(entries)
print(f'Forest templates match catalog and generator: {count} entries in {len(files)} artworks')
