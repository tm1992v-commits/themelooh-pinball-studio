# SPDX-License-Identifier: GPL-3.0-or-later
# confronta_numeri.py ATTESO AVUTO : testo identico, numeri con decimali uguali entro 0,02 o il 2%. Uscita 0 = uguali.
import re,sys
a,b=[open(f).read().split('\n') for f in sys.argv[1:3]]; k=0
R=re.compile(r'-?\d*\.?\d+(?:E-?\d+)?')
for i in range(max(len(a),len(b))):
    x,y=(a[i] if i<len(a) else '(manca)'),(b[i] if i<len(b) else '(manca)')
    p,q=[float(n) for n in R.findall(x)],[float(n) for n in R.findall(y)]
    if R.sub('#',x)!=R.sub('#',y) or len(p)!=len(q) or any(abs(u-v)>max(.02,.02*abs(u)) for u,v in zip(p,q)):
        k+=1
        if k<=8: print(f'riga {i+1}\n  atteso {x}\n  avuto  {y}')
print('righe',len(a),'differenze',k); sys.exit(k>0)
