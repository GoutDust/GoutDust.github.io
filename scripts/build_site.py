"""Refresh static result tables and a checksum index; standard library only.

Run from any directory. This does not run statistical models. Narrative text and
headline numbers in index.html must be reviewed if the analysis changes.
"""
import csv
import hashlib
import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / 'results'


def read(name):
    with (RESULTS / name).open(encoding='utf-8-sig', newline='') as handle:
        return list(csv.DictReader(handle))


def ci(row):
    return '{:.2f} ({:.2f}–{:.2f})'.format(
        *[float(row[key]) for key in ('adjusted_OR', 'CI_lower', 'CI_upper')])


def pvalue(value):
    value = float(value)
    return '<0.001' if value < 0.001 else f'{value:.4f}'


def tr(values, highlight=False):
    cells = ''.join(f'<td>{html.escape(str(value))}</td>' for value in values)
    attributes = ' class="highlight"' if highlight else ''
    return f'<tr{attributes}>{cells}</tr>'


labels = {'organic_dust': 'Organic dust', 'mineral_dust': 'Mineral dust',
          'diesel_exhaust': 'Occupational exhaust fumes', 'other_fumes': 'Other gases, vapors, or fumes'}
rows = read('step3_four_exposure_models_domain.csv')
rows.sort(key=lambda row: list(labels).index(row['exposure']))
exposure = '\n'.join(tr([labels[row['exposure']], f"{int(row['N']):,}", ci(row),
                         pvalue(row['p_value']), pvalue(row['p_holm'])],
                        row['exposure'] == 'organic_dust') for row in rows)

primary = read('step2_primary_model_domain.csv')[0]
sensitivity_specs = [('Primary model', primary)]
for filename, translations in [
    ('step7_sensitivity_models_domain.csv', ['Additionally adjusted for alcohol history', 'Additionally adjusted for alcohol history and serum creatinine']),
    ('step13_occupation_sensitivity_domain.csv', ['Core model, same occupation-complete sample', 'Additionally adjusted for longest-held occupation']),
    ('step13_industry_sensitivity_domain.csv', ['Core model, same industry-complete sample', 'Additionally adjusted for longest-held industry proxy']),
    ('step13_joint_model_same_sample_comparison_domain.csv', ['Core model, same joint-complete sample', 'Mutually adjusted for all four exposures'])]:
    sensitivity_specs.extend(zip(translations, read(filename)))
sensitivity = '\n'.join(tr([label, f"{int(row['N']):,}", ci(row), pvalue(row['p_value'])])
                        for label, row in sensitivity_specs)
duration = []
for label, row in zip(['Never exposed (reference)', '<5 years', '5–9 years', '≥10 years'],
                      read('step8_corrected_domain_duration_categories.csv')):
    duration.append(tr([label, '1.00 (reference)' if row['CI_lower'] == 'NA' else ci(row),
                        '—' if row['p_value'] == 'NA' else pvalue(row['p_value'])]))

page = (ROOT / 'index.html').read_text(encoding='utf-8')
for marker, content in [('EXPOSURE_ROWS', exposure), ('SENSITIVITY_ROWS', sensitivity),
                        ('DURATION_ROWS', '\n'.join(duration))]:
    start, end = f'<!-- {marker} -->', f'<!-- END_{marker} -->'
    replacement = start + '\n' + content + '\n' + end
    pattern = re.escape(start) + r'(?:[\s\S]*?' + re.escape(end) + r')?'
    page, count = re.subn(pattern, lambda _: replacement, page)
    if count != 1:
        raise ValueError(f'Expected one marker: {marker}, got {count}')
(ROOT / 'index.html').write_text(page, encoding='utf-8')

manifest = []
for path in sorted(RESULTS.iterdir()):
    if path.suffix in ('.csv', '.png', '.pdf', '.txt'):
        manifest.append({'file': path.name, 'bytes': path.stat().st_size,
                         'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
(RESULTS / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

# Catch broken local links, including section anchors, before deployment.
ids = set(re.findall(r'\bid="([^"]+)"', page))
for url in re.findall(r'(?:href|src)="([^"]+)"', page):
    if url.startswith(('https:', 'http:', 'mailto:', 'data:')) or url == '#':
        continue
    if url.startswith('#'):
        if url[1:] not in ids:
            raise ValueError(f'Missing anchor: {url}')
    elif not (ROOT / url.split('#')[0]).is_file():
        raise FileNotFoundError(url)
print(f'Refreshed 3 result tables; indexed {len(manifest)} outputs; local links OK.')
