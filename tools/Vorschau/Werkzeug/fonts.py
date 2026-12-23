import json, glob
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
metrics={}
def rename(f,family,weight):
    for r in list(f['name'].names):
        if r.nameID in (1,16): f['name'].setName(family,r.nameID,r.platformID,r.platEncID,r.langID)
        if r.nameID in (2,17): f['name'].setName('Regular',r.nameID,r.platformID,r.platEncID,r.langID)
        if r.nameID in (4,6): f['name'].setName(family.replace(' ','')+str(weight),r.nameID,r.platformID,r.platEncID,r.langID)
    f['OS/2'].usWeightClass=weight
def dump(f,key):
    u=f['head'].unitsPerEm; cm=f.getBestCmap(); h=f['hmtx']
    chars=''.join(chr(c) for c in range(32,383))+'–—„“”‚‘’…·×−%°€µ•≥≤→←′″'
    metrics[key]={c: round(h[cm[ord(c)]][0]/u,4) for c in chars if ord(c) in cm}
b='node_modules/@fontsource/inter/files/'
for w in (400,500,600,700,800):
    f=TTFont(b+f'inter-latin-{w}-normal.woff2'); f.flavor=None; rename(f,'Prev Text',w); f.save(f'fonts/text-{w}.ttf'); dump(f,f'n{w}')
v='node_modules/@fontsource-variable/mona-sans/files/mona-sans-latin-standard-normal.woff2'
print({a.axisTag:(a.minValue,a.maxValue) for a in TTFont(v)['fvar'].axes})
for w in (700,800):
    f=TTFont(v); loc={'wdth':125,'wght':w}
    for a in f['fvar'].axes:
        if a.axisTag not in loc: loc[a.axisTag]=a.defaultValue
    f=instantiateVariableFont(f,loc); f.flavor=None; rename(f,'Prev Wide',w); f.save(f'fonts/wide-{w}.ttf'); dump(f,f'x{w}')
json.dump(metrics,open('metrics.json','w'),ensure_ascii=False)
print({k:len(v) for k,v in metrics.items()}, metrics['n400']['ä'], metrics['x800'].get('ß'), '−' in metrics['n400'])
