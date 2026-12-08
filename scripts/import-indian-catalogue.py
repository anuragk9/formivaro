#!/usr/bin/env python3
"""Convert the published Katori full CSV to a validated local JSON catalogue."""
import argparse,csv,json,re,decimal,pathlib,hashlib
p=argparse.ArgumentParser(); p.add_argument('csv',type=pathlib.Path); p.add_argument('output',type=pathlib.Path); p.add_argument('--version',default='2026.11.17'); a=p.parse_args()
if not re.fullmatch(r'\d{4}\.\d{2}\.\d{2}',a.version): p.error('Invalid dataset version')
raw=a.csv.read_bytes(); rows=[]; seen=set()
with a.csv.open(encoding='utf-8-sig',newline='') as f:
 for row in csv.DictReader(f):
  slug=row['slug'].strip(); prep=row['preparation'].strip(); name=row['dish'].strip()+' ('+prep+')'
  if not re.fullmatch(r'[a-z0-9-]{1,80}',slug) or prep not in ('home','restaurant','dhaba') or len(name)>120: raise ValueError('Invalid dish identity')
  key=f'{a.version}:{slug}:{prep}'
  if key in seen: raise ValueError('Duplicate '+key)
  seen.add(key)
  vals=[decimal.Decimal(row[c]) for c in ('kcal_per_100g','protein_g_per_100g','carbs_g_per_100g','fat_g_per_100g','serving_g')]
  if any(not v.is_finite() or v<0 for v in vals) or vals[0]>1000 or sum(vals[1:4])>100 or not 0<vals[4]<=5000: raise ValueError('Invalid nutrition: '+key)
  if any(v.normalize().as_tuple().exponent < -3 for v in vals[:4]): raise ValueError('Unsupported nutrient precision: '+key)
  if not row['serving'].strip() or not row['fdc_ids'].strip() or not row['url'].startswith('https://getkatori.com/calories/'): raise ValueError('Missing provenance: '+key)
  rows.append(dict(id=key,name=name,slug=slug,preparation=prep,serving=row['serving'][:200],servingGrams=float(vals[4]),kcalPer100g=float(vals[0]),proteinPer100g=float(vals[1]),carbsPer100g=float(vals[2]),fatPer100g=float(vals[3]),sourceUrl=row['url'],fdcIds=row['fdc_ids']))
if not rows or len(rows)>5000: raise ValueError('Invalid catalogue size')
if a.version=='2026.11.17' and len(rows)!=128: raise ValueError(f'Expected 128 rows, found {len(rows)}; obtain the full published CSV and correct version')
a.output.parent.mkdir(parents=True,exist_ok=True); temp=a.output.with_suffix('.tmp'); temp.write_text(json.dumps({'version':a.version,'sha256':hashlib.sha256(raw).hexdigest(),'attribution':'Data: Katori Indian food nutrition dataset, getkatori.com/data (CC BY 4.0)','foods':rows},ensure_ascii=False,indent=2),encoding='utf-8'); temp.replace(a.output); print(f'Imported {len(rows)} recipe records to {a.output}')
