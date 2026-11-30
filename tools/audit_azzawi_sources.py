from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import json
import re
import subprocess
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
AUDIO=Path(r'C:\Users\Ac\Documents\CODING PROJECTS\QURAAN APP\mushaf\مصطفى رعد العزاوي')
FFMPEG=str(ROOT/'.tooling/bin/ffmpeg.exe')
OUTPUT=ROOT/'assets/data/azzawi-timings/source-offsets.json'

def duration(path):
    result=subprocess.run([FFMPEG,'-hide_banner','-i',str(path)],capture_output=True)
    match=re.search(rb'Duration: (\d+):(\d+):([\d.]+)',result.stderr)
    assert match,str(path)
    h,m,s=map(float,match.groups());return h*3600+m*60+s

def pcm(source,start=0,seconds=15):
    options=['-rw_timeout','20000000'] if str(source).startswith('https:') else []
    result=subprocess.run([FFMPEG,'-v','error',*options,'-ss',str(start),'-i',str(source),
      '-t',str(seconds),'-ac','1','-ar','8000','-f','f32le','pipe:1'],capture_output=True,timeout=45)
    if result.returncode:raise RuntimeError(result.stderr.decode('utf-8',errors='replace')[-500:])
    return np.frombuffer(result.stdout,dtype='<f4')

def correlate(a,b):
    assert len(a)>8000 and len(b)>8000
    n=1<<(len(a)+len(b)-1).bit_length()
    corr=np.fft.irfft(np.fft.rfft(a,n)*np.conj(np.fft.rfft(b,n)),n)
    k=int(np.argmax(corr));lag=k if k<=n//2 else k-n
    score=float(corr[k]/max(1e-12,np.linalg.norm(a)*np.linalg.norm(b)))
    return score,lag/8

def audit(surah):
    local=AUDIO/f'{surah:03}.mp3';seconds=duration(local)
    remote=f'https://server8.mp3quran.net/ra3ad/{surah:03}.mp3'
    checkpoints=sorted({0,round(max(0,seconds/2-7.5),2),round(max(0,seconds-18),2)})
    checks=[]
    for at in checkpoints:
        try:
            score,lag=correlate(pcm(local,at),pcm(remote,at))
            checks.append({'at_sec':at,'correlation':round(score,5),'local_minus_remote_ms':round(lag,2)})
        except Exception as error:checks.append({'at_sec':at,'error':str(error)})
    good=[r for r in checks if 'error' not in r and r['correlation']>=.9 and abs(r['local_minus_remote_ms'])<2000]
    spread=max((r['local_minus_remote_ms'] for r in good),default=0)-min((r['local_minus_remote_ms'] for r in good),default=0)
    verified=len(good)==len(checks) and spread<=100
    offset=-float(np.median([r['local_minus_remote_ms'] for r in good])) if good else 0
    return surah,{'source_url':remote,'local_duration_seconds':round(seconds,3),
      'offset_ms':round(offset,2),'verified':verified,'checks':checks}

if __name__=='__main__':
    results=json.loads(OUTPUT.read_text()) if OUTPUT.exists() else {}
    jobs=[s for s in range(1,115) if str(s) not in results]
    with ThreadPoolExecutor(max_workers=2) as pool:
        for future in as_completed([pool.submit(audit,s) for s in jobs]):
            s,result=future.result();results[str(s)]=result
            OUTPUT.parent.mkdir(parents=True,exist_ok=True)
            OUTPUT.write_text(json.dumps(results,separators=(',',':')),encoding='utf-8')
            print(f'SOURCE {s}: verified={result["verified"]}; offset={result["offset_ms"]}; {len(results)}/114',flush=True)
