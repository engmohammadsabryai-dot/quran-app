from pathlib import Path
import os
import shutil
import sys
import time
import json
import hashlib

ROOT=Path(__file__).resolve().parents[1]
AUDIO=Path(r'C:\Users\Ac\Documents\CODING PROJECTS\QURAAN APP\mushaf\مصطفى رعد العزاوي')
OUTPUT=ROOT/'assets/data/azzawi-timings'

def prepare():
    import imageio_ffmpeg
    binary=ROOT/'.tooling/bin/ffmpeg.exe'
    binary.parent.mkdir(parents=True,exist_ok=True)
    if not binary.exists():shutil.copyfile(imageio_ffmpeg.get_ffmpeg_exe(),binary)
    os.environ['PATH']=str(binary.parent)+os.pathsep+os.environ['PATH']
    import quran_word_align.align as align
    align.MODEL=ROOT/'.alignment-cache/quran-asr-tiny.int8.onnx'
    align.MODEL.parent.mkdir(parents=True,exist_ok=True)
    return align

def run(surah):
    align=prepare()
    from quran_word_align.cli import own_file
    source=AUDIO/f'{surah:03}.mp3'
    out=ROOT/f'artifacts/azzawi-alignment/words/{surah:03}'
    started=time.time()
    own_file(source,surah,1,'hafs',None,out,1.0,['json','srt'])
    words=json.loads((out/f'{surah:03}.json').read_text())
    verses=[]
    review=[]
    expected=align.mushaf_words('hafs')
    for ayah in sorted(int(k) for k in words):
        rows=words[str(ayah)]
        if not rows:continue
        scores=sorted(float(r[3]) for r in rows)
        confidence=scores[len(scores)//2]
        heard={int(r[0]) for r in rows}
        target={int(r[0]) for r in expected[(surah,ayah)]}
        complete=target.issubset(heard)
        start=min(r[1] for r in rows);end=max(r[2] for r in rows)
        if confidence<.5 or not complete or end<=start:review.append(ayah)
        verses.append({'ayah':ayah,'start_time':start,'end_time':end,
          'confidence':round(confidence,4),'word_coverage':round(len(target&heard)/len(target),4),
          'needs_review':ayah in review})
    OUTPUT.mkdir(parents=True,exist_ok=True)
    result={'surah':surah,'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),
      'method':'quran-word-align 0.3.0 / quran-asr-tiny int8 CTC forced alignment',
      'model_sha256':align.MODEL_SHA256,'generated_from_actual_audio':True,
      'manual_review':False,'ayahs':verses,'review_ayahs':review,
      'seconds':round(time.time()-started,2)}
    (OUTPUT/f'{surah:03}.json').write_text(json.dumps(result,ensure_ascii=False,separators=(',',':')),encoding='utf-8')
    print(json.dumps({'surah':surah,'verses':len(verses),'review':review,'seconds':result['seconds']}),flush=True)
    return result

if __name__=='__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    for s in map(int,sys.argv[1:] or ['1']):run(s)
