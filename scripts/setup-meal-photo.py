#!/usr/bin/env python3
"""Add only missing iOS image picker privacy strings, preserving other settings."""
import pathlib,plistlib,re,sys
p=pathlib.Path('apps/mobile-flutter/ios/Runner/Info.plist')
s=p.read_text(); old=plistlib.loads(s.encode()); entries={'NSCameraUsageDescription':'Take a meal photo to suggest foods for your diary.','NSPhotoLibraryUsageDescription':'Choose a meal photo to suggest foods for your diary.'}
new=''.join(f'\t<key>{k}</key>\n\t<string>{v}</string>\n' for k,v in entries.items() if k not in old)
if new:
 matches=list(re.finditer(r'</dict>\s*</plist>\s*$',s));
 if len(matches)!=1: sys.exit('Cannot locate root plist dictionary; edit manually')
 s=s[:matches[0].start()]+new+s[matches[0].start():]; plistlib.loads(s.encode()); p.write_text(s)
print('iOS photo permission descriptions present.')
