"""Render static project figures from the fixed MNIST trace and board logs."""
from html import escape
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs/figures"
INK, MUTED, LINE = "#102941", "#496178", "#d8e4ec"
TEAL, BLUE, GOLD = "#00766d", "#2258b0", "#a34410"
MINT, ICE, SAND = "#d9f4ec", "#e5efff", "#ffecd7"
WHITE = "#ffffff"


def fmt(x, places=0):
    return f"{x:,.{places}f}".translate(str.maketrans(",.", ".,"))


class Figure:
    def __init__(self, height, number, title):
        self.height = height
        self.image = Image.new("RGB", (2400, height*2), WHITE)
        self.draw = ImageDraw.Draw(self.image)
        self.svg = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 {height}" width="1200" height="{height}">',
                    f"<title>{escape(title)}</title>"]
        self.box(0, 0, 1200, height, WHITE)
        self.text(48, 38, f"TinyCNN    /    {number:02d}", 17, TEAL, True)
        self.text(1152, 38, "TANG NANO 9K     •     INT8", 17, MUTED, True, "end")
        self.text(48, 91, title, 36, INK, True)

    def box(self, x, y, w, h, color, radius=0):
        self.draw.rounded_rectangle((2*x, 2*y, 2*(x+w)-1, 2*(y+h)-1), 2*radius, color)
        self.svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{radius}" fill="{color}"/>')

    def text(self, x, y, value, size=20, color=INK, bold=False, anchor="start"):
        font = ImageFont.truetype("segoeuib.ttf" if bold else "segoeui.ttf", size*2)
        align = {"start": "l", "middle": "m", "end": "r"}[anchor]
        self.draw.text((2*x, 2*y), str(value), color, font, anchor=align+"m")
        weight = 700 if bold else 400
        self.svg.append(f'<text x="{x}" y="{y}" fill="{color}" font-family="Segoe UI,Arial,sans-serif" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}" dominant-baseline="central">{escape(str(value))}</text>')

    def arrow(self, points, color=MUTED):
        x,y = points[-1]
        a,b = points[-2]
        dx,dy = int(np.sign(x-a)),int(np.sign(y-b))
        head = [(x,y), (x-12*dx+7*dy,y-12*dy+7*dx), (x-12*dx-7*dy,y-12*dy-7*dx)]
        for shape, tag in [(points,"polyline"), (head,"polygon")]:
            coords = " ".join(f"{a},{b}" for a,b in shape)
            style = f'fill="none" stroke="{color}" stroke-width="3"' if tag=="polyline" else f'fill="{color}"'
            self.svg.append(f'<{tag} points="{coords}" {style}/>')
            pixels = [(2*a,2*b) for a,b in shape]
            if tag=="polyline":
                self.draw.line(pixels, color, 6)
            else:
                self.draw.polygon(pixels, color)

    def node(self, x, y, w, title, sub, bg=ICE, fg=BLUE):
        self.box(x,y,w,86,bg,12)
        self.text(x+w/2,y+28,title,22,fg,True,"middle")
        self.text(x+w/2,y+59,sub,17,INK,False,"middle")

    def heat(self, x, y, data, step):
        stops = [(12,32,59),(17,110,139),(34,198,158),(255,234,132)]
        for (r,c),v in np.ndenumerate(data):
            t = 3*int(v)/127
            i = min(int(t),2)
            rgb = [round(a+(b-a)*(t-i)) for a,b in zip(stops[i],stops[i+1])]
            self.box(x+c*step,y+r*step,step,step,"#%02x%02x%02x"%tuple(rgb))

    def save(self, name, note):
        self.box(48,self.height-67,1104,2,LINE)
        self.text(48,self.height-35,note,17,MUTED)
        (OUT/f"{name}.svg").write_text("\n".join(self.svg+["</svg>"]),encoding="utf8")
        self.image.save(OUT/f"{name}.png", optimize=True)


def system(sample, row):
    f=Figure(510,1,"Bir rakam FPGA’da nasıl tanınır?")
    f.box(48,141,250,280,ICE,18)
    f.text(173,175,"Bilgisayar",24,BLUE,True,"middle")
    f.heat(103,208,sample,5)
    f.text(173,384,"28 × 28 piksel",20,INK,True,"middle")
    f.box(630,141,522,280,INK,18)
    f.text(662,179,"FPGA  /  Tang Nano 9K",25,WHITE,True)
    for i,label in enumerate(["Özellikleri çıkar","10 skoru hesapla","En büyüğünü seç"]):
        y=242+55*i
        f.text(663,y,f"0{i+1}",19,"#78dfcc",True)
        f.text(707,y,label,20,WHITE)
    f.box(941,214,178,173,MINT,14)
    f.text(1030,247,"Tahmin",19,TEAL,True,"middle")
    f.text(1030,310,row["prediction"],76,INK,True,"middle")
    f.text(1030,363,fmt(max(row["logits"]))+" puan",17,TEAL,True,"middle")
    f.text(464,187,"784 bayt giriş",21,BLUE,True,"middle")
    f.arrow([(312,218),(616,218)],BLUE)
    f.text(464,264,"UART  •  115200 baud",18,MUTED,False,"middle")
    f.arrow([(616,310),(312,310)],TEAL)
    f.text(464,345,"Sınıf ve 10 skor",21,TEAL,True,"middle")
    f.text(464,376,"+ çevrim sayısı",18,MUTED,False,"middle")
    f.save("system","MNIST test örneği 0   •   8 MAC kart kaydı   •   Python görüntüyü hazırlar, FPGA sınıflandırır.")


def features(trace,row):
    f=Figure(830,2,"Piksellerden sınıf skorlarına")
    for x,key,label,shape,step,cols in [
        (48,"input","Giriş","28 × 28",5,1),(222,"conv1","Conv1","4 × 26 × 26",3,2),
        (418,"pool1","Pool1","4 × 13 × 13",6,2),(618,"conv2","Conv2","8 × 11 × 11",5,4),
        (894,"pool2","Pool2","8 × 5 × 5",11,4)]:
        f.text(x,155,label,23,INK,True)
        f.text(x,187,shape,18,MUTED)
        for i,data in enumerate(trace[key]):
            d=step*len(data)+8
            f.heat(x+i%cols*d,213+i//cols*d,data,step)
    f.text(48,414,"Python INT8  •  Conv haritaları ReLU sonrasını gösterir.",18,MUTED)
    f.text(797,414,"0",17,INK)
    f.heat(820,404,np.linspace(0,127,20).reshape(1,20),14)
    f.text(1110,414,"127",17,INK)
    f.box(48,451,1104,2,LINE)
    f.text(48,484,"Kartın ürettiği 10 sınıf skoru",23,INK,True)
    f.text(1152,484,"En yüksek skor  →  7",21,TEAL,True,"end")
    f.box(48,590,1104,2,LINE)
    for i,v in enumerate(row["logits"]):
        x=104+110*i
        h=round(v/410)
        color=TEAL if i==row["prediction"] else BLUE if v>0 else MUTED
        f.box(x-26,590-max(h,0),52,max(abs(h),1),color)
        f.text(x,590-h+(-16 if v>0 else 16),fmt(v),17,color,True,"middle")
        f.text(x,735,str(i),18,INK,True,"middle")
    f.save("features","Alt sıra rakam sınıflarını gösterir. Skorlar işaretli INT32 değerleridir. Harita boyutları kanal × yükseklik × genişlik sırasındadır.")


def architecture():
    f=Figure(850,3,"RTL veri yolu ve bellekler")
    f.box(48,138,1104,72,INK,12)
    f.text(72,174,"inference_ctrl",23,WHITE,True)
    f.text(1124,174,"Conv1   →   Pool1   →   Conv2   →   Pool2   →   Dense",21,WHITE,True,"end")
    f.node(48,257,223,"UART RX","Paket ve CRC")
    f.node(344,257,208,"Banka A","Giriş veya Pool")
    f.node(633,257,230,"MAC dizisi","1, 4 veya 8 MAC",MINT,TEAL)
    f.node(926,257,226,"Ağırlık ROM’u","Ağırlık ve bias",SAND,GOLD)
    f.arrow([(271,300),(344,300)],BLUE)
    f.arrow([(552,300),(633,300)],BLUE)
    f.arrow([(926,300),(863,300)],GOLD)
    f.node(633,440,230,"Nicemleme","INT8 ve ReLU",MINT,TEAL)
    f.node(344,440,208,"Banka B","Conv çıktısı")
    f.node(48,440,223,"MaxPool","2 × 2 maksimum",MINT,TEAL)
    f.arrow([(712,343),(712,440)],TEAL)
    f.text(694,393,"Conv",18,TEAL,True,"end")
    f.arrow([(633,483),(552,483)],BLUE)
    f.arrow([(344,483),(271,483)],BLUE)
    f.arrow([(158,440),(158,388),(447,388),(447,343)],BLUE)
    f.text(292,414,"A’ya geri yaz",17,BLUE,True,"middle")
    f.arrow([(811,343),(811,386),(1039,386),(1039,440)],TEAL)
    f.text(977,413,"Dense",18,TEAL,True,"middle")
    f.node(926,440,226,"10 logit","INT32 skorlar",MINT,TEAL)
    f.node(926,613,226,"Argmax","En büyük skor",MINT,TEAL)
    f.arrow([(1039,526),(1039,613)],TEAL)
    f.node(344,613,278,"UART TX","Sonuç paketi")
    f.arrow([(926,656),(622,656)],TEAL)
    f.text(774,633,"Sınıf",18,TEAL,True,"middle")
    f.arrow([(969,526),(969,571),(543,571),(543,613)],TEAL)
    f.text(750,550,"10 skor",17,TEAL,True,"middle")
    f.arrow([(344,656),(179,656)],BLUE)
    f.text(48,656,"Bilgisayar",20,BLUE,True)
    f.text(48,747,"Denetleyici, katman sırasını ve bellek seçimini yönetir. Sonuç paketine çevrim sayısını da ekler.",19,MUTED)
    f.save("rtl","Oklar işlem sırasındaki veri akışını gösterir. Evrişim ve Dense aynı MAC birimlerini kullanır.")


def performance(logs,resources):
    f=Figure(790,4,"Paralel hesaplamanın hız ve kaynak maliyeti")
    summaries=[item["summary"] for item in logs]
    times=[s["cycles"][0]*1000/s["clock_hz"] for s in summaries]
    f.text(48,152,"Çekirdek süresi",24,INK,True)
    f.text(647,152,"DSP kullanımı",24,INK,True)
    for i,(n,t,dsp) in enumerate(zip((1,4,8),times,resources)):
        y=214+67*i
        color=[MUTED,BLUE,TEAL][i]
        for x,scale,value in [(48,t/3,fmt(t,3)+" ms"),(647,dsp/10,"%"+fmt(dsp*10))]:
            f.text(x,y,f"{n} MAC",19,color,True)
            f.box(x+83,y-13,316,26,LINE,4)
            f.box(x+83,y-13,round(316*scale),26,color,4)
            f.text(x+412,y,value,19,INK,True)
    f.box(48,398,1104,2,LINE)
    f.text(48,442,"Bir görüntü için geçen toplam süre",24,INK,True)
    f.text(1152,442,"UART dahil",18,MUTED,True,"end")
    for i,(n,t,s) in enumerate(zip((1,4,8),times,summaries)):
        y=498+i*55
        f.text(48,y,f"{n} MAC",19,INK,True)
        split=round((s["mean_ms"]-t)*10)
        f.box(145,y-12,split,24,"#bbd0e9")
        f.box(145+split,y-12,round(10*t),24,TEAL)
        f.text(964,y,fmt(s["mean_ms"],2)+" ms",18,INK,True)
        f.text(1152,y,fmt(s["fps"],2)+" FPS",18,INK,True,"end")
    f.box(145,656,18,18,"#bbd0e9")
    f.text(175,665,"İletişim ve diğer gecikmeler",18,MUTED)
    f.box(500,656,18,18,TEAL)
    f.text(530,665,"FPGA çekirdeği",18,TEAL)
    gain=100*(summaries[-1]["fps"]/summaries[0]["fps"]-1)
    f.save("performance",f"27 MHz   •   100 görüntü / yapılandırma   •   8 MAC ile çekirdek {fmt(times[0]/times[2],2)}× hızlandı. Uçtan uca hız %{fmt(gain,1)} arttı.")


def main():
    OUT.mkdir(exist_ok=True)
    logs=[json.loads((ROOT/f"results/hardware/{key}.json").read_text())
          for key in ("v1","v2_mac4","v2_mac8")]
    with np.load(ROOT/"tests/vectors/mnist100.npz") as v:
        idx=int(np.flatnonzero(v["index"]==0)[0])
        trace={k:v[k][idx] for k in v.files}
    for log in logs:
        row=next(r for r in log["rows"] if r["index"]==0)
        np.testing.assert_array_equal(row["logits"],trace["logits"])
        assert row["prediction"]==trace["prediction"]==7
    system(trace["input"][0],row)
    features(trace,row)
    architecture()
    # Gowin P&R, docs/ip10.md. DSP blocks include shared requantization.
    performance(logs,[5.5,6,10])


if __name__=="__main__":
    main()
