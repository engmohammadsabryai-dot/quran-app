from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path
import json
import sys
from align_azzawi import run, OUTPUT, AUDIO, ROOT

def main():
    sys.stdout.reconfigure(encoding='utf-8')
    jobs=[s for s in range(1,115) if not (OUTPUT/f'{s:03}.json').exists()]
    jobs.sort(key=lambda s:(AUDIO/f'{s:03}.mp3').stat().st_size,reverse=True)
    completed=114-len(jobs)
    errors=[]
    with ProcessPoolExecutor(max_workers=3) as pool:
        futures={pool.submit(run,s):s for s in jobs}
        for future in as_completed(futures):
            surah=futures[future]
            try:
                result=future.result();completed+=1
                print(f'PROGRESS {completed}/114; surah={surah}; review={len(result["review_ayahs"])}',flush=True)
            except Exception as error:
                errors.append({'surah':surah,'error':str(error)})
                print(f'ERROR surah={surah}: {error}',flush=True)
    report={'completed_surahs':completed,'errors':errors}
    (ROOT/'artifacts/azzawi-alignment/batch-report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    if errors:raise SystemExit(1)

if __name__=='__main__':main()
