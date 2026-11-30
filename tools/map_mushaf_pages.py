from pathlib import Path
import json, xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
pages={};differences=[]
starts=[(int(n.attrib['sura']),int(n.attrib['aya'])) for n in ET.parse(root/'assets/data/quran-data.xml').getroot().find('pages')]
for page in range(1,605):
    for rect in json.loads((root/f'assets/mushaf/{page:03}.json').read_text())['rects']:
        surah,ayah=rect[:2];key=f'{surah}_{ayah}'
        assert key not in pages or pages[key]==page
        pages[key]=page
for key,page in pages.items():
    verse=tuple(map(int,key.split('_')))
    canonical=max(i+1 for i,start in enumerate(starts) if verse>=start)
    if canonical!=page:differences.append({'verse':key,'tanzil_page':canonical,'source_page':page})
assert len(pages)==6236
(root/'assets/mushaf/page-map.json').write_text(json.dumps(pages,separators=(',',':')))
(root/'assets/mushaf/pagination-differences.json').write_text(json.dumps(differences,indent=2))
print(f'Mapped {len(pages)} verses; {len(differences)} pagination differences preserved explicitly')
