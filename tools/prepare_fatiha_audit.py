from pathlib import Path
import re,json
ROOT=Path(__file__).resolve().parents[1]
text=(ROOT/'lib/core/constants/app_constants.dart').read_text(encoding='utf8')
section=text[text.index('static const List<ReciterInfo> availableReciters'):text.index('static List<ReciterInfo> getRecitersForRiwayah')]
jobs=[]
for block in re.findall(r'ReciterInfo\((.*?)\n    \)',section,re.S):
    def field(name):
        found=re.search(r'\b'+name+r":\s*'([^']*)'",block)
        return found[1] if found else None
    reader,folder=field('id'),field('cdnSubfolder')
    if not folder or field('riwayahId')!='hafs':continue
    for verse in range(1,8):
        jobs.append({'reader':reader,'ayah':verse,'url':f'https://everyayah.com/data/{folder}/001{verse:03}.mp3',
          'file':str(ROOT/f'assets/audio/fatiha_{reader}_{verse}.mp3')})
assert len(jobs)>=63,len(jobs)
(ROOT/'artifacts/fatiha-downloads.json').write_text(json.dumps(jobs,indent=2))
print(len(jobs),'Fatiha verse sources')
