from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import json
import urllib.request
from audit_azzawi_sources import ROOT,AUDIO,OUTPUT,pcm,correlate

def recheck(item):
    surah,row=item
    destination=ROOT/f'artifacts/source-check/azzawi-{int(surah):03}.mp3'
    if not destination.exists():
        temporary=destination.with_suffix('.part')
        with urllib.request.urlopen(row['source_url'],timeout=90) as response,temporary.open('wb') as out:
            while data:=response.read(1024*1024):out.write(data)
        temporary.replace(destination)
    checks=[]
    timings=json.loads((ROOT/f'assets/data/azzawi-timings/{int(surah):03}.json').read_text())['ayahs']
    start=timings[0]['start_time']/1000+.25
    end=timings[-1]['end_time']/1000-.25
    checkpoints=[start,(start+end)/2-7.5,end-15]
    for at in checkpoints:
        score,lag=correlate(pcm(AUDIO/f'{int(surah):03}.mp3',at),pcm(destination,at))
        checks.append({'at_sec':at,'correlation':round(score,5),'local_minus_remote_ms':round(lag,2)})
    offsets=sorted(r['local_minus_remote_ms'] for r in checks)
    row['verified']=all(r['correlation']>=.9 for r in checks) and offsets[-1]-offsets[0]<=100
    row['offset_ms']=-offsets[len(offsets)//2]
    row['checks']=checks
    row['downloaded_source_checked']=True
    row['check_scope']='Quran speech, excluding opening and closing supplications'
    return surah,row

if __name__=='__main__':
    rows=json.loads(OUTPUT.read_text())
    jobs=[(s,r) for s,r in rows.items() if not r['verified']]
    with ThreadPoolExecutor(max_workers=3) as pool:
        for future in as_completed([pool.submit(recheck,item) for item in jobs]):
            try:
                s,row=future.result();rows[s]=row
                OUTPUT.write_text(json.dumps(rows,separators=(',',':')),encoding='utf-8')
                print(f'RECHECK {s}: {row["verified"]}; offset {row["offset_ms"]}',flush=True)
            except Exception as error:print(f'RECHECK ERROR {error}',flush=True)
