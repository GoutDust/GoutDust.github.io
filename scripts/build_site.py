"""Refresh the primary finding, package analysis code, and check site links."""
import csv
import hashlib
import json
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
with (ROOT / 'results/step2_primary_model_domain.csv').open(encoding='utf-8-sig', newline='') as handle:
    primary = next(csv.DictReader(handle))
values = {
    'SAMPLE_N': f"{int(primary['N']):,}",
    'GOUT_N': f"{int(primary['gout_cases']):,}",
    'PRIMARY_OR': f"{float(primary['adjusted_OR']):.2f}",
    'PRIMARY_CI': f"{float(primary['CI_lower']):.2f}–{float(primary['CI_upper']):.2f}",
}
page_path = ROOT / 'index.html'
page = page_path.read_text(encoding='utf-8')
for marker, value in values.items():
    start, end = f'<!-- {marker} -->', f'<!-- END_{marker} -->'
    pattern = re.escape(start) + r'[\s\S]*?' + re.escape(end)
    page, count = re.subn(pattern, lambda _: start + value + end, page)
    if not count:
        raise ValueError(f'Missing result marker: {marker}')
page_path.write_text(page, encoding='utf-8')

# Keep the repository's output checksums current when a figure is regenerated.
manifest = []
for path in sorted((ROOT / 'results').iterdir()):
    if path.suffix in ('.csv', '.png', '.pdf', '.txt'):
        manifest.append({'file': path.name, 'bytes': path.stat().st_size,
                         'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
(ROOT / 'results/manifest.json').write_text(
    json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

archive_dir = ROOT / 'downloads'
archive_dir.mkdir(exist_ok=True)
files = sorted(ROOT.glob('*.R')) + [ROOT / 'scripts/download_data.R', ROOT / 'README.md']
with zipfile.ZipFile(archive_dir / 'GoutDust-analysis-code.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
    for path in files:
        archive.write(path, Path('GoutDust-analysis-code') / path.relative_to(ROOT))

# Verify that the downloadable archive contains the current plotting source.
with zipfile.ZipFile(archive_dir / 'GoutDust-analysis-code.zip') as archive:
    flow_script = ROOT / 'Step 5_Create the participant flow diagram.R'
    archived = archive.read('GoutDust-analysis-code/' + flow_script.name)
    if archived != flow_script.read_bytes():
        raise ValueError('The downloadable Figure 1 script is out of date.')

ids = set(re.findall(r'\bid="([^"]+)"', page))
for url in re.findall(r'(?:href|src)="([^"]+)"', page):
    if url.startswith(('https:', 'http:', 'mailto:', 'data:')):
        continue
    if url.startswith('#'):
        if url[1:] not in ids:
            raise ValueError(f'Missing anchor: {url}')
    elif not (ROOT / url.split('#')[0]).is_file():
        raise FileNotFoundError(url)
if re.search(r'[\u4e00-\u9fff]', page):
    raise ValueError('The website must remain entirely in English.')
print(f'Refreshed the primary result, packaged {len(files)} code/instruction files, and checked all local links.')
