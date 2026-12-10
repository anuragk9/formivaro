#!/usr/bin/env python3
"""Create reviewed mappings from a local RepDB free-tier folder, then install stills.
No network calls, no premium preview files, no automatic mapping approval.
"""
import argparse,csv,difflib,json,re,subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('dataset',type=Path,help='Extracted free dataset root with exercises.json');p.add_argument('mapping',type=Path);m=p.add_mutually_exclusive_group(required=True);m.add_argument('--prepare',action='store_true');m.add_argument('--check',action='store_true');m.add_argument('--apply',action='store_true');p.add_argument('--accept-in-app-license',action='store_true');a=p.parse_args()
root=Path.cwd(); mobile=root/'apps/mobile-flutter'; dst=mobile/'assets/exercise_media'; plan=root/'services/backend-spring-boot/src/main/java/com/formivaro/workout/internal/WorkoutPlan.java'; dataset=a.dataset.resolve()
try:
    own=dict(re.findall(r'new Exercise\("([^"\n]+)","([^"\n]+)"',plan.read_text()))
    if len(own)<102: raise ValueError('Install launch candidate first')
    data=json.loads((dataset/'exercises.json').read_text())
    records={e['id']:e for e in data['exercises']}
    norm=lambda s:re.sub(r'[^a-z0-9]','',s.lower())
    if a.prepare:
        if a.mapping.exists():raise ValueError('Mapping exists; do not overwrite review')
        with a.mapping.open('w',newline='') as f:
            w=csv.writer(f);w.writerow(['formivaro_id','formivaro_name','repdb_id','repdb_name','approved'])
            for i,n in own.items():
                matches=sorted(records.values(),key=lambda e:max(difflib.SequenceMatcher(None,norm(n),norm(e['name_en'])).ratio(),difflib.SequenceMatcher(None,norm(i),norm(e['id'])).ratio()),reverse=True)
                e=matches[0];w.writerow([i,n,e['id'],e['name_en'],'NO'])
        print('Review every match against actual movement, equipment, muscles and photos. Set approved=YES only for verified exact matches.');raise SystemExit(0)
    if not a.accept_in_app_license:raise ValueError('Read provider LICENSE-DATA.md and pass --accept-in-app-license')
    if not (dataset/'LICENSE-DATA.md').exists():raise ValueError('Provider license file missing; use official free distribution')
    manifest_path=dst/'manifest.json';manifest=json.loads(manifest_path.read_text()) if manifest_path.exists() else {}; copies={};seen=set()
    with a.mapping.open(newline='') as f:
        for row in csv.DictReader(f):
            if row['approved'].strip().upper()!='YES':continue
            i=row['formivaro_id'];r=records.get(row['repdb_id']);
            if i not in own or r is None or i in seen or own[i]!=row['formivaro_name']:raise ValueError('Invalid or duplicate mapping '+i)
            seen.add(i);flat=r['images']['flat'];start=flat.get('start') or flat.get('main');peak=flat.get('peak');
            if not start:raise ValueError('No free still '+i)
            record=dict(manifest.get(i,{}))
            for key,rel,suffix in [('poster',start,'.webp'),('peak',peak,'-peak.webp')]:
                if not rel:record.pop(key,None);continue
                if not isinstance(rel,str) or not re.fullmatch(r'images/flat/[a-zA-Z0-9_.-]+\.webp',rel):raise ValueError('Not an allowed free image path')
                source=(dataset/rel).resolve()
                if not source.is_relative_to(dataset):raise ValueError('Path traversal')
                b=source.read_bytes()
                if len(b)>3_000_000 or b[:4]!=b'RIFF' or b[8:12]!=b'WEBP':raise ValueError('Invalid WebP')
                filename=i+suffix;copies[dst/filename]=b;record[key]='assets/exercise_media/'+filename
            record['credit']=('Existing animation: '+record['credit']+' · ' if record.get('asset') and record.get('credit') else '')+'Exercise data by RepDB (repdb.co) · Free-tier illustrations';record['source']='https://repdb.co';record['license']='RepDB Free Tier License v1.0';record['providerId']=r['id'];manifest[i]=record
    if not seen:raise ValueError('No reviewed rows; approve matching entries first')
    pubspec=mobile/'pubspec.yaml';text=pubspec.read_text()
    if '  - assets/exercise_media/' not in text and not re.search(r'^\s*-\s*assets/exercise_media/\s*$',text,re.M):
        f=re.search(r'^flutter:\s*\n',text,re.M)
        if not f:raise ValueError('Missing Flutter pubspec section')
        block=text[f.end():];assets=re.search(r'^  assets:\s*\n',block,re.M)
        if assets: at=f.end()+assets.end();text=text[:at]+'    - assets/exercise_media/\n'+text[at:]
        else: at=f.end();text=text[:at]+'  assets:\n    - assets/exercise_media/\n'+text[at:]
    print(f'{len(seen)} approved exercises; {len(copies)} stills. Existing GIF files are preserved. No motion generated.')
    if a.apply:
        dst.mkdir(parents=True,exist_ok=True)
        for path,b in copies.items():path.write_bytes(b)
        manifest_path.write_text(json.dumps(manifest,indent=2)+'\n');pubspec.write_text(text)
        credit=mobile/'EXERCISE_MEDIA_CREDITS.md';credit.write_text('Exercise data by [RepDB (repdb.co)](https://repdb.co). Free-tier in-app illustrations only. [Licence](https://github.com/RepDB/exercise-dataset/blob/main/LICENSE-DATA.md). Do not redistribute as a dataset.\n')
        print('Installed locally. Review all image/ID pairs and include attribution in release documentation; do not publish source media as a dataset.')
    else:print('No files changed.')
except (ValueError,OSError,KeyError,TypeError) as e: print('Stopped:',e);raise SystemExit(1)
