import urllib.request
import json
import sys

sys.stdout.reconfigure(encoding='utf-8')

url = 'https://www.mp3quran.net/api/v3/reciters?language=ar'
req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
with urllib.request.urlopen(req, timeout=15) as resp:
    data = json.loads(resp.read().decode('utf-8'))
    for r in data.get('reciters', []):
        name = r.get('name', '')
        if any(k in name for k in ['صوفي', 'عبد الرشيد', 'عبدالرشيد', 'كوشي', 'دوكالي']):
            print(f"=== {r.get('id')}: {name} ===")
            for m in r.get('moshaf', []):
                print(f"   [{m.get('id')}] {m.get('name')} -> {m.get('server')}")
