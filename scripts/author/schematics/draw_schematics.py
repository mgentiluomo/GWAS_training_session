"""Draw the precise teaching schematics A.1, A.2, P.1 and P.3 as SVG files.

These schematics carry a logic that must be exact (which haplotype matches,
which segments are copied, which variants form a credible set), so they are
drawn from code with checks instead of an image generator.

Run from the repository root:
    python -B scripts/author/schematics/draw_schematics.py
    node scripts/author/schematics/render_schematics.mjs
The PNG files are written to Figures/schematics/.
"""
from pathlib import Path

OUT = Path(__file__).resolve().parents[3] / "Figures" / "schematics"
OUT.mkdir(parents=True, exist_ok=True)
W,H=1600,900
BLUE="#1f5f99"; ORANGE="#d9822b"; NAVY="#24496b"; GREY="#8a877f"; LIGHT="#ece8de"; FG="#1c1b19"
FONT="font-family:'DM Sans',Arial,sans-serif"
def svg(body,title):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><rect width="100%" height="100%" fill="white"/><text x="{W/2}" y="70" text-anchor="middle" style="{FONT};font-size:44px;font-weight:700" fill="{FG}">{title}</text>{body}</svg>'
def t(x,y,s,size=26,anchor="start",w=400,col=FG):
    return f'<text x="{x}" y="{y}" text-anchor="{anchor}" style="{FONT};font-size:{size}px;font-weight:{w}" fill="{col}">{s}</text>'
def sym(a,x,y,filled=True,r=17):
    if a=="A":
        return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{BLUE if filled else "white"}" stroke="{BLUE}" stroke-width="4"/>'
    return f'<rect x="{x-r}" y="{y-r}" width="{2*r}" height="{2*r}" fill="{ORANGE if filled else "white"}" stroke="{ORANGE}" stroke-width="4"/>'

# ---------- A.1 ----------
study="A?B?A?A?B?"
refs=["BABAABABBA","AABBBABBAA","BBAAABAABA","AAABAAAABB","ABBAAAAABA"]
match=4
assert all(refs[match][i]==study[i] for i in range(0,10,2))
for k,r in enumerate(refs):
    if k!=match: assert any(r[i]!=study[i] for i in range(0,10,2)),k
x0,dx=520,95; xs=[x0+i*dx for i in range(10)]
b=[]
b.append(t(80,168,"site",22,w=600,col=GREY))
for i,x in enumerate(xs): b.append(t(x,168,str(i+1),22,"middle",600,GREY))
def row(y,seq,label,outline=False,hollow=()):
    out=[f'<rect x="{x0-45}" y="{y-30}" width="{dx*9+90}" height="60" rx="30" fill="{LIGHT if not outline else "white"}" stroke="{FG if outline else LIGHT}" stroke-width="{5 if outline else 1}"/>']
    out.append(t(x0-70,y+9,label,26,"end",600))
    for i,a in enumerate(seq):
        if a=="?":
            out.append(f'<rect x="{xs[i]-17}" y="{y-17}" width="34" height="34" fill="white" stroke="{GREY}" stroke-width="3" stroke-dasharray="5 4"/>'+t(xs[i],y+9,"?",24,"middle",700,GREY))
        else: out.append(sym(a,xs[i],y,filled=i not in hollow))
    return "".join(out)
b.append(row(220,study,"study sample (array)"))
ys=[330,400,470,540,610]
for k,(r,y) in enumerate(zip(refs,ys)):
    b.append(row(y,r,"matching haplotype" if k==match else ("reference panel" if k==1 else ("(sequenced)" if k==2 else "")),outline=(k==match)))
imputed="".join(refs[match][i] if study[i]=="?" else study[i] for i in range(10))
for i in range(1,10,2):
    b.append(f'<line x1="{xs[i]}" y1="{ys[match]+30}" x2="{xs[i]}" y2="{742}" stroke="{NAVY}" stroke-width="3" stroke-dasharray="7 6" marker-end="url(#ar)"/>')
b.append(row(780,imputed,"after imputation",hollow=set(range(1,10,2))))
leg_y=855
b.append(sym("A",420,leg_y-8,r=13)+t(445,leg_y,"allele A",24))
b.append(sym("B",590,leg_y-8,r=13)+t(615,leg_y,"allele B",24))
b.append(f'<circle cx="760" cy="{leg_y-8}" r="13" fill="{GREY}" stroke="{GREY}" stroke-width="4"/>'+t(785,leg_y,"filled: measured",24))
b.append(f'<circle cx="990" cy="{leg_y-8}" r="13" fill="white" stroke="{GREY}" stroke-width="4"/>'+t(1015,leg_y,"hollow: imputed from the matching haplotype",24))
defs=f'<defs><marker id="ar" markerWidth="10" markerHeight="10" refX="8" refY="5" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{NAVY}"/></marker></defs>'
open(OUT / "sA-1_shared_haplotypes.svg","w").write(svg(defs+"".join(b),"Why imputation works: shared haplotypes"))

# ---------- A.2 ----------
pats=[("#1f5f99","none"),("#d9822b","dots"),("#6a3d9a","stripes"),("#2e8b57","cross"),("#b8860b","grid"),("#7a7a7a","diag2")]
defs='<defs>'
defs+=f'<marker id="ar" markerWidth="10" markerHeight="10" refX="8" refY="5" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{NAVY}"/></marker>'
def pattern(pid,col,kind):
    s=f'<pattern id="{pid}" width="16" height="16" patternUnits="userSpaceOnUse"><rect width="16" height="16" fill="{col}" opacity="0.35"/>'
    if kind=="dots": s+=f'<circle cx="8" cy="8" r="3" fill="{col}"/>'
    if kind=="stripes": s+=f'<path d="M0,16 L16,0" stroke="{col}" stroke-width="3"/>'
    if kind=="cross": s+=f'<path d="M0,8 H16 M8,0 V16" stroke="{col}" stroke-width="2.5"/>'
    if kind=="grid": s+=f'<rect x="3" y="3" width="10" height="10" fill="none" stroke="{col}" stroke-width="2.5"/>'
    if kind=="diag2": s+=f'<path d="M0,0 L16,16" stroke="{col}" stroke-width="3"/>'
    return s+'</pattern>'
for k,(c,kind) in enumerate(pats): defs+=pattern(f"p{k}",c,kind)
defs+='</defs>'
b=[]
X0,X1=380,1480; seg=[X0,655,930,1205,X1]
ry=[160,225,290,355,420,485]
for k,y in enumerate(ry):
    b.append(f'<rect x="{X0}" y="{y-20}" width="{X1-X0}" height="40" rx="8" fill="url(#p{k})" stroke="{pats[k][0]}" stroke-width="3"/>')
    b.append(t(X0-25,y+9,f"reference {k+1}",26,"end",600))
src=[1,4,0,4]  # reference 2,5,1,5 (0-based)
sy=720
for j in range(4):
    k=src[j]
    b.append(f'<rect x="{seg[j]}" y="{sy-30}" width="{seg[j+1]-seg[j]}" height="60" fill="url(#p{k})" stroke="{pats[k][0]}" stroke-width="4"/>')
    b.append(f'<rect x="{seg[j]+4}" y="{ry[k]-22}" width="{seg[j+1]-seg[j]-8}" height="44" rx="6" fill="none" stroke="{FG}" stroke-width="4"/>')
    mx=(seg[j]+seg[j+1])/2
    b.append(f'<line x1="{mx}" y1="{ry[k]+24}" x2="{mx}" y2="{sy-38}" stroke="{NAVY}" stroke-width="3" stroke-dasharray="8 6" marker-end="url(#ar)"/>')
    b.append(t(mx,sy+62,f"copied from reference {k+1}",22,"middle",500,GREY))
b.append(f'<rect x="{X0}" y="{sy-30}" width="{X1-X0}" height="60" fill="none" stroke="{FG}" stroke-width="3"/>')
b.append(t(X0-25,sy+9,"study haplotype",26,"end",700))
for j in (1,2,3):
    x=seg[j]
    b.append(f'<path d="M{x-12},{sy-62} L{x+12},{sy-62} L{x},{sy-42} z" fill="{FG}"/>')
b.append(f'<path d="{"M"}{X0+20},{852} l24,0 l-12,20 z" fill="{FG}"/>')
b.append(t(X0+56,870,"switch point: a past recombination joins two reference haplotypes",24,"start",500))
b.append(t(W/2,825,"Phasing estimates the study haplotypes. Imputation then fills each stretch from the reference haplotype it resembles.",24,"middle",400,GREY))
open(OUT / "sA-2_haplotype_mosaic.svg","w").write(svg(defs+"".join(b),"A haplotype as a mosaic of reference haplotypes"))

# ---------- P.1 ----------
b=[defs]
ax0,ax1,ay=150,1450,560
mb=lambda kb: ax0+(kb+1000)/2000*(ax1-ax0)  # -1000..+1000 kb
b.append(f'<line x1="{ax0}" y1="{ay}" x2="{ax1}" y2="{ay}" stroke="{FG}" stroke-width="6"/>')
import random; random.seed(3)
for kb in range(-950,951,38):
    x=mb(kb+random.randint(-12,12)); inside=abs(kb)<=500
    h=random.randint(40,150) if inside else random.randint(25,70)
    b.append(f'<line x1="{x}" y1="{ay}" x2="{x}" y2="{ay-h}" stroke="{BLUE if inside else GREY}" stroke-width="5"/>')
    if inside: b.append(f'<circle cx="{x}" cy="{ay-h}" r="6" fill="{BLUE}"/>')
    else: b.append(f'<rect x="{x-5}" y="{ay-h-5}" width="10" height="10" fill="white" stroke="{GREY}" stroke-width="2.5"/>')
lx=mb(0)
b.append(f'<line x1="{lx}" y1="{ay}" x2="{lx}" y2="{ay-330}" stroke="{ORANGE}" stroke-width="9"/>')
b.append(f'<path d="M{lx-22},{ay-330} L{lx+22},{ay-330} L{lx},{ay-370} z" fill="{ORANGE}"/>')
b.append(t(lx,ay-385,"lead variant",30,"middle",700))
bl,br=mb(-500),mb(500); by=ay+70
b.append(f'<path d="M{bl},{by-25} V{by} H{br} V{by-25}" fill="none" stroke="{NAVY}" stroke-width="5"/>')
b.append(t(lx,by+45,"locus: 500 kb on each side of the lead variant",30,"middle",700,NAVY))
b.append(t(mb(-260),ay-200,"variants of the locus",26,"middle",600,BLUE))
b.append(t(mb(-780),ay-120,"outside the locus",26,"middle",600,GREY))
b.append(t(mb(780),ay-120,"outside the locus",26,"middle",600,GREY))
sy2=ay+160
for kb in (-1000,-500,0,500,1000):
    x=mb(kb); b.append(f'<line x1="{x}" y1="{sy2-10}" x2="{x}" y2="{sy2+10}" stroke="{FG}" stroke-width="3"/>')
    b.append(t(x,sy2+42,("0" if kb==0 else f"{kb:+d} kb").replace("-","\u2212"),24,"middle",500))
b.append(f'<line x1="{ax0}" y1="{sy2}" x2="{ax1}" y2="{sy2}" stroke="{FG}" stroke-width="3"/>')
b.append(t(ax1,sy2+80,"distance from the lead variant",24,"end",500,GREY))
open(OUT / "sP-1_locus_window.svg","w").write(svg("".join(b),"From clumps to loci"))

# ---------- P.3 ----------
b=[]
def column(x0,vals,title,bracket_n,label):
    out=[t(x0+300,150,title,30,"middle",700)]
    bw=520; y=200
    cum=0
    for i,v in enumerate(vals):
        inset=i<bracket_n
        out.append(f'<rect x="{x0}" y="{y}" width="{max(6,bw*v)}" height="46" fill="{BLUE if inset else "white"}" stroke="{BLUE}" stroke-width="3"/>')
        out.append(t(x0+max(6,bw*v)+12,y+32,(f"{v:.2f}" if v>=0.01 else "&lt;0.01"),24,"start",600 if inset else 400, FG if inset else GREY))
        y+=62
    top,bot=200,200+62*bracket_n-16
    out.append(f'<path d="M{x0-20},{top} H{x0-40} V{bot} H{x0-20}" fill="none" stroke="{ORANGE}" stroke-width="5"/>')
    out.append(t(x0+300,720,label,26,"middle",700,ORANGE))
    return "".join(out)
left=[0.62,0.34,0.02,0.01,0.004,0.003,0.002,0.001]
right=[0.97,0.01,0.008,0.005,0.003,0.002,0.001,0.001]
assert abs(sum(left)-1)<1e-9 and abs(sum(right)-1)<1e-9
b.append(column(150,left,"two candidate variants",2,"95% credible set: 2 variants (0.62 + 0.34 = 0.96)"))
b.append(column(900,right,"one variant explains the signal",1,"95% credible set: 1 variant (0.97)"))
b.append(t(W/2,800,"Each bar is the posterior probability that this variant is the causal one. The probabilities of a locus add up to 1.",24,"middle",400,GREY))
b.append(t(W/2,840,"Schematic values, not course data. A credible set is the smallest group of variants whose probabilities add up to at least 0.95.",24,"middle",400,GREY))
open(OUT / "sP-3_credible_sets.svg","w").write(svg("".join(b),"Fine-mapping and credible sets"))
print("Schematics written to", OUT)
