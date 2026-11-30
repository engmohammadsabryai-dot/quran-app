from concurrent.futures import ProcessPoolExecutor,as_completed
from pathlib import Path
import json,hashlib,subprocess
import numpy as np
from align_azzawi import ROOT,prepare
MODEL=None
def audit(job):
    global MODEL
    align=prepare()
    if MODEL is None:MODEL=align.Model()
    file=Path(job['file'])
    wave=align.decode(file)
    if 'start_ms' in job:wave=wave[job['start_ms']*16:job['end_ms']*16]
    seconds=len(wave)/16000
    assert .25 < seconds < 180,(job,seconds)
    assert float(np.max(np.abs(wave)))>.001,(job,'silent')
    result={**job,'bytes':file.stat().st_size,'sha256':hashlib.sha256(file.read_bytes()).hexdigest(),'seconds':round(seconds,3),'decode':'passed'}
    if job['ayah']==3:
        words=align.mushaf_words('hafs')[1,3]
        lp=MODEL.log_probs(wave)
        heard=align.align(lp,[align.letters(w) for _,w in words])
        score=float(np.median([h.confidence for h in heard]))
        result['verse3_confidence']=round(score,4)
        result['verse3_word_coverage']=len({h.word for h in heard})/len(words)
        assert result['verse3_word_coverage']==1 and score>=.5,(job,score)
    return result
if __name__=='__main__':
    jobs=json.loads((ROOT/'artifacts/fatiha-downloads.json').read_text())
    soufi=json.loads((ROOT/'assets/data/soufi-fatiha-timing.json').read_text())[2]
    azzawi=json.loads((ROOT/'assets/data/azzawi-timings/001.json').read_text())['ayahs'][2]
    for reader,file,timing,url in [
      ('abdulrasheed_soufi','soufi_surah_001.mp3',soufi,'https://cdn.mp3quran.net/audio/abdulrasheed-sufi/r3/001.mp3'),
      ('mustafa_azzawi','azzawi_surah_001.mp3',azzawi,'user-provided recording')]:
        jobs.append({'reader':reader,'ayah':3,'url':url,'file':str(ROOT/'assets/audio'/file),'start_ms':timing['start_time'],'end_ms':timing['end_time']})
    results=[]
    with ProcessPoolExecutor(max_workers=3) as pool:
        for future in as_completed([pool.submit(audit,j) for j in jobs]):results.append(future.result())
    results.sort(key=lambda r:(r['reader'],r['ayah']))
    for row in results:row['file']='assets/audio/'+Path(row['file']).name
    (ROOT/'assets/data/fatiha-audio-sources.json').write_text(json.dumps({'checked':'2026-11-30','method':'FFmpeg full decode; verse 3 CTC text match (automatic, not manual listening)','files':results},indent=2),encoding='utf8')
    print('Validated',len(results),'Fatiha files; verse 3 is present for',sum(r['ayah']==3 for r in results),'Hafs readers')
