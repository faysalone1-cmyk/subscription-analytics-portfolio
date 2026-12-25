"""Generate a static portfolio preview from the dashboard's aggregate snapshot."""
import json
from pathlib import Path
from html import escape

root = Path(__file__).resolve().parent
raw = (root / "dashboard_data.js").read_text()
data = json.loads(raw.split("window.SKILLSPRING_DATA = ", 1)[1].strip().rstrip(";"))
rows = sorted(data["mrr"], key=lambda r: r["snapshot_month"])
r = rows[-1]
parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="780" viewBox="0 0 1200 780" role="img" aria-label="SkillSpring executive dashboard preview">']
def rect(x,y,w,h,fill,rx=0,stroke="none"):
    parts.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}"/>')
def text(x,y,value,size=14,color="#292b28",weight=400,font="Arial, sans-serif"):
    parts.append(f'<text x="{x}" y="{y}" fill="{color}" font-family="{font}" font-size="{size}" font-weight="{weight}">{escape(str(value))}</text>')
def eur(v):
    return f"€{v:,.0f}"
rect(0,0,1200,780,"#f3efe6")
rect(0,0,225,780,"#253e35")
rect(20,25,38,38,"#e9c88d",19)
text(32,51,"S",23,"#253e35",700)
text(69,41,"SKILLSPRING",15,"#fff7e7",700)
text(69,58,"Subscription analytics",10,"#d3dfd1")
text(24,105,"DASHBOARD",11,"#b6c8b7",700)
rect(13,122,198,43,"#3d5948",9)
rect(13,128,3,31,"#e9c88d",2)
for y,label in [(149,"Executive Overview"),(194,"Conversion & Payments"),(239,"Activation & Retention")]:
    text(28,y,label,14,"#fff7e7" if y==149 else "#d3dfd1",600)
rect(15,664,193,90,"#344d41",12)
text(27,686,"About this view",12,"#fff7e7",700)
text(27,706,"Generated demonstration",11,"#d3dfd1")
text(27,722,"data · aggregate snapshot",11,"#d3dfd1")
text(250,35,"Portfolio  /  Subscription health",13,"#65665e")
text(988,35,"Through 30 Jun 2026",12,"#65665e")
text(250,94,"Revenue health at a glance",36,"#253e35",500,"Georgia, serif")
text(250,120,"Recurring revenue, current subscription base, and the monthly movement behind the close.",14,"#65665e")
rect(250,140,922,48,"#eaeedf",10)
text(264,159,"SNAPSHOT MONTH",10,"#405846",700)
text(264,178,"Jun 2026",13,"#253e35",600)
text(450,169,"Applies to MRR, ARR and subscription counts",12,"#65665e")
trial=sum(x["converted_trial_count"] for x in data["trial"])/sum(x["eligible_trial_count"] for x in data["trial"])
cards=[("Ending MRR",eur(r["ending_mrr_eur"]),"Jun 2026 · month end"),("Annualized run rate",eur(r["arr_eur"]),"MRR × 12"),("Active subscriptions",f'{r["active_subscription_count"]:,}',"Subscription instances"),("Trial conversion",f"{trial*100:.2f}%","All mature cohorts")]
for i,(label,value,foot) in enumerate(cards):
    x=250+i*233
    rect(x,205,220,111,"#fffdf8",14,"#e4dfd4")
    text(x+15,229,label,12,"#65665e",600)
    text(x+15,267,value,25,"#253e35",700)
    text(x+15,297,foot,11,"#65665e")
rect(250,333,595,399,"#fffdf8",15,"#e4dfd4")
text(270,362,"Monthly ending MRR",16,"#292b28",700)
text(270,382,"Select a point to inspect that month’s bridge.",12,"#65665e")
lo=0; hi=max(x["ending_mrr_eur"] for x in rows)*1.12
coords=[]
for i,x in enumerate(rows):
    px=318+i*505/(len(rows)-1);py=534-x["ending_mrr_eur"]/hi*130
    coords.append((px,py))
for q in (0,.5,1):
    y=534-q*130
    parts.append(f'<path d="M318 {y} H823" stroke="#e4dfd4"/>')
    text(267,y+4,f"€{hi*q/1000:.0f}k",10,"#65665e")
points=" ".join(f"{x:.1f},{y:.1f}" for x,y in coords)
parts.append(f'<polygon points="318,534 {points} 823,534" fill="#dbe7d7"/><polyline points="{points}" fill="none" stroke="#426d58" stroke-width="3" stroke-linejoin="round"/>')
for i,(x,y) in enumerate(coords):
    parts.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="3" fill="#426d58"/>')
    if i%4==0 or i==len(coords)-1:
        text(x-14,553,rows[i]["snapshot_month"][:7],9,"#65665e")
text(270,580,"Monthly MRR bridge",14,"#292b28",700)
components=[("New MRR",r["new_mrr_eur"]),("Expansion",r["expansion_mrr_eur"]),("Payment status",r["payment_status_mrr_change_eur"]),("Contraction",-abs(r["contraction_mrr_eur"])),("Churn",-abs(r["churned_mrr_eur"]))]
scale=max(abs(v) for _,v in components)
for i,(label,v) in enumerate(components):
    y=600+i*24
    text(270,y+9,label,11,"#65665e")
    rect(385,y,310,8,"#e9e9d8",4)
    rect(385,y,max(2,310*abs(v)/scale),8,"#537c60" if v>=0 else "#ad5144",4)
    text(705,y+9,("+" if v>=0 else "−")+eur(abs(v)),11,"#292b28",600)
rect(860,333,312,399,"#354f40",15)
text(879,365,"MOVEMENT READOUT",11,"#d3dfd1",700)
text(879,405,"New MRR",23,"#fff7e7",700)
text(879,436,"New subscriptions reached paid",13,"#d3dfd1")
text(879,455,"status during the month.",13,"#d3dfd1")
text(879,510,"Selected component",12,"#d3dfd1")
text(879,542,"+"+eur(r["new_mrr_eur"]),22,"#fff7e7",700)
text(879,682,"Bridge residual",12,"#d3dfd1")
text(879,704,"€0.00 · Jun 2026",15,"#fff7e7",700)
text(250,758,"Dashboard preview · generated demonstration data · aggregate snapshot",11,"#65665e")
parts.append("</svg>")
out=root.parent.parent/"docs/assets/dashboard-overview.svg"
out.write_text("\n".join(parts)+"\n")
print(out)
