"""Re-align overlapping verse groups acoustically, with a monotonic CTC path.

Original first-pass words remain in artifacts for auditing. No estimated timings
are substituted for absent audio (the supplied Nuh recording ends at verse 23).
"""
from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path
import json, subprocess, hashlib, os
import numpy as np
from align_azzawi import ROOT, AUDIO, OUTPUT, prepare

def refine(surah):
    align=prepare();align.REPEAT_PENALTY=1e9
    data=json.loads((OUTPUT/f'{surah:03}.json').read_text())
    rows=data['ayahs']; groups=[]
    for i in range(len(rows)-1):
        if rows[i]['end_time']>rows[i+1]['start_time']:
            if groups and i<=groups[-1][1]:groups[-1][1]=i+1
            else:groups.append([i,i+1])
    if not groups:return surah,0,[]
    model=align.Model(); words=align.mushaf_words('hafs');details=[]
    for first,last in groups:
        a,b=rows[first]['ayah'],rows[last]['ayah']
        start=max(0,rows[first]['start_time']/1000-2)
        end=rows[last]['end_time']/1000+2
        result=subprocess.run([str(ROOT/'.tooling/bin/ffmpeg.exe'),'-v','error','-ss',str(start),
            '-i',str(AUDIO/f'{surah:03}.mp3'),'-t',str(end-start),'-ac','1','-ar','16000','-f','f32le','pipe:1'],capture_output=True,check=True)
        wave=np.frombuffer(result.stdout,dtype='<f4');lp=model.log_probs(wave)
        before=words.get((surah,a-1),[])[-4:] if a>1 else align.opening_words(surah==1)
        own=[(v,w) for v in range(a,b+1) for w in words[surah,v]]
        after=words.get((surah,b+1),[])[:4]
        tokens=[t for _,t in before]+[w[1] for _,w in own]+[t for _,t in after]
        heard=align.align(lp,[align.letters(t) for t in tokens],repeat_from=len(before),repeat_to=len(before)+len(own))
        for index in range(first,last+1):
            row=rows[index];v=row['ayah']
            mine=[h for h in heard if len(before)<=h.word<len(before)+len(own) and own[h.word-len(before)][0]==v]
            target=words[surah,v];coverage=len({own[h.word-len(before)][1][0] for h in mine})/len(target)
            if not mine or coverage<1:raise ValueError(f'Incomplete refined {surah}:{v}, {coverage}')
            row['start_time']=round((start+min(h.start for h in mine)*align.FRAME)*1000)
            row['end_time']=round((start+(max(h.end for h in mine)+1)*align.FRAME)*1000)
            row['confidence']=round(float(np.median([h.confidence for h in mine])),4)
            row['word_coverage']=coverage
            row['needs_review']=row['confidence']<.5
            row['boundary_refined']=True
        details.append([a,b])
    # CTC frame rounding / voice tails must never include the following verse.
    for left,right in zip(rows,rows[1:]):
        if left['end_time']>right['start_time']:
            left['end_time']=right['start_time']
            left['tail_limited_to_next_verse']=True
    data['review_ayahs']=[r['ayah'] for r in rows if r['needs_review']]
    data['refinement']='Monotonic CTC acoustic realignment of overlapping groups; 40 ms frames'
    data['refined_groups']=details
    (OUTPUT/f'{surah:03}.json').write_text(json.dumps(data,ensure_ascii=False,separators=(',',':')),encoding='utf8')
    return surah,len(groups),data['review_ayahs']

if __name__=='__main__':
    with ProcessPoolExecutor(max_workers=3) as pool:
        for f in as_completed([pool.submit(refine,s) for s in range(1,115)]):
            print(f.result(),flush=True)
