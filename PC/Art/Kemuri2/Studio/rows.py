from pathlib import Path
import sys,json
base=Path(sys.argv[1])
for i in range(8):
    for row in json.loads((base/('F'+str(i)+'.json')).read_text())['banks']:
        print(*row[:4])
