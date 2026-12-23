import csv, re, sys, collections, html, unicodedata, json
csv.field_size_limit(10**9)
def f(x):
    try:
        v=float(x); return v if v==v and abs(v)<1e7 else None
    except: return None
def ean_ok(c):
    if len(c) not in (8,12,13,14): return False
    d=[int(x) for x in c]; s=0
    for i,x in enumerate(reversed(d[:-1])): s+=x*(3 if i%2==0 else 1)
    return (10-s%10)%10==d[-1]
bad=re.compile(r"(?i)pet-food|dog-food|cat-food|non-food|cosmetic|open-beauty|household|shampoo|zahnpasta|tobacco")
stat=collections.Counter(); out=[]; seen=set()
for line in open("off_de.tsv",encoding="utf-8",errors="replace"):
    r=line.rstrip("\n").split("\t")
    if len(r)<30: stat["kurz"]+=1; continue
    code,name,gen,qty,brand,cats,sserv,servq,prodq,scans,compl,kcal,kj,fat,sat,carb,sug,fib,prot,salt,alc,vd,vc,vb12,kal,ca,fe,mg,caf,mod=r[:30]
    code=code.lstrip("0") or "0"
    code=code.zfill(8) if len(code)<=8 else code.zfill(13)
    if not ean_ok(code): stat["ean"]+=1; continue
    if code in seen: stat["dopp"]+=1; continue
    if bad.search(cats): stat["nonfood"]+=1; continue
    kc,kjv=f(kcal),f(kj)
    if kc is None and kjv is not None: kc=kjv/4.184
    v={k:f(x) for k,x in dict(fat=fat,sat=sat,carb=carb,sug=sug,fib=fib,prot=prot,salt=salt,alc=alc).items()}
    if kc is None or any(v[k] is None for k in ("fat","carb","prot")): stat["makros fehlen"]+=1; continue
    if not (0<=kc<=905) or any(v[k] is not None and not(0<=v[k]<=100.5) for k in v): stat["bereich"]+=1; continue
    if v["fat"]+v["carb"]+v["prot"]>104: stat["summe"]+=1; continue
    if (v["sat"] or 0)>v["fat"]+0.6: v["sat"]=None
    if (v["sug"] or 0)>v["carb"]+0.6: v["sug"]=None
    est=9*v["fat"]+4*v["carb"]+4*v["prot"]+2*(v["fib"] or 0)+(7*0.789*(v["alc"] or 0))
    if abs(est-kc)>max(35,0.22*max(est,kc)): stat["energie passt nicht"]+=1; continue
    n=html.unescape(html.unescape(name)); n=re.sub(r"\s+"," ",n).strip(" -–,;.*")
    if len(n)<2 or not re.search(r"[A-Za-zÄÖÜäöüß]{2}",n): stat["name"]+=1; continue
    if sum(ord(c)>0x24f for c in n)>len(n)*0.2: stat["schrift"]+=1; continue
    b=html.unescape(html.unescape(brand)).split(",")[0].strip()
    seen.add(code); stat["ok"]+=1
    out.append((code,n,b,qty,f(servq),sserv,f(prodq),int(f(scans) or 0),f(compl) or 0,kc,v,cats,dict(vd=f(vd),vc=f(vc),b12=f(vb12),k=f(kal),ca=f(ca),fe=f(fe),mg=f(mg),caf=f(caf)),int(f(mod) or 0)))
print(stat)
sc=[o[7] for o in out]
for t in (1,2,3,5,10,20): print("scans>=",t,sum(s>=t for s in sc))
import pickle; pickle.dump(out,open("off_clean.pkl","wb"))
out.sort(key=lambda o:-o[7])
for o in out[:25]: print(o[0],o[1][:50],"|",o[2],"|",o[3],"|",o[4],o[5],"|",o[7],round(o[9]))
