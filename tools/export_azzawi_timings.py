from pathlib import Path
import hashlib, json, shutil

ROOT=Path(__file__).resolve().parents[1]
OUTPUT=ROOT/'artifacts/azzawi-timings'
TEXT={(r['chapter'],r['verse']):r['text'] for r in json.loads((ROOT/'assets/data/kfgqpc-hafs.json').read_text(encoding='utf8'))['quran']}
def stamp(ms):
    h,remainder=divmod(ms,3600000);m,remainder=divmod(remainder,60000);s,ms=divmod(remainder,1000)
    return f'{h:02}:{m:02}:{s:02},{ms:03}'

def main():
    OUTPUT.mkdir(parents=True,exist_ok=True)
    report={'surahs':114,'timed_verses':0,'expected_verses':6236,'manual_review':False,
      'missing_audio':[{'surah':71,'ayahs':[24,25,26,27,28],'reason':'Supplied recording ends at verse 23; no fabricated timestamps'}],
      'low_confidence_verses':[],'overlaps':[],'source_hashes':{},'timing_hashes':{}}
    for surah in range(1,115):
        name=f'{surah:03}.json';file=ROOT/'assets/data/azzawi-timings'/name
        data=json.loads(file.read_text(encoding='utf8'));rows=data['ayahs']
        report['timed_verses']+=len(rows)
        report['source_hashes'][str(surah)]=data['source_sha256']
        report['timing_hashes'][name]=hashlib.sha256(file.read_bytes()).hexdigest()
        for row in rows:
            assert row['end_time']>row['start_time']
            if row['needs_review']:report['low_confidence_verses'].append({'surah':surah,**row})
        for a,b in zip(rows,rows[1:]):
            if a['end_time']>b['start_time']:report['overlaps'].append([surah,a['ayah'],b['ayah']])
        shutil.copyfile(file,OUTPUT/name)
        srt='\n\n'.join(f"{i+1}\n{stamp(r['start_time'])} --> {stamp(r['end_time'])}\n{TEXT[surah,r['ayah']]}" for i,r in enumerate(rows))+'\n'
        (OUTPUT/f'{surah:03}.srt').write_text(srt,encoding='utf8')
    assert report['timed_verses']==6231 and not report['overlaps']
    (OUTPUT/'QA-report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
    shutil.copyfile(ROOT/'assets/data/azzawi-timings/source-offsets.json',OUTPUT/'source-offsets.json')
    print(json.dumps({k:report[k] for k in ['surahs','timed_verses','manual_review']}))
    print('Low confidence:',len(report['low_confidence_verses']))
if __name__=='__main__':main()
