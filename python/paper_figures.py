"""Build editable paper figures with python-pptx 1.0.2."""
from io import BytesIO
import json
from pathlib import Path

import numpy as np
from PIL import Image
from pptx import Presentation
from pptx.util import Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE, MSO_CONNECTOR
from pptx.enum.chart import XL_CHART_TYPE, XL_TICK_LABEL_POSITION, XL_LABEL_POSITION
from pptx.chart.data import CategoryChartData
from pptx.oxml.xmlchemy import OxmlElement

root = Path(__file__).resolve().parents[1]
dest = root / "docs/figures/TinyCNN.pptx"
logs = [json.loads((root/f"results/hardware/{name}.json").read_text())
        for name in ("v1","v2_mac4","v2_mac8")]
prs = Presentation()
prs.slide_width, prs.slide_height = Pt(900), Pt(540)
prs.core_properties.title = "Tang Nano 9K üzerinde INT8 TinyCNN"
prs.core_properties.author = "FPGA INT8 CNN Accelerator"
ink, blue, gray, light = "18232C","215676","465562","D0D7DC"
rgb = RGBColor.from_string


def text(x,y,w,h,value,size=13,bold=False,align="center",color=ink,serif=False):
    shape = slide.shapes.add_textbox(Pt(x),Pt(y),Pt(w),Pt(h))
    shape.name = value[:55]
    tf = shape.text_frame
    tf.auto_size = None
    tf.word_wrap = False
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = {"left":PP_ALIGN.LEFT,"center":PP_ALIGN.CENTER,"right":PP_ALIGN.RIGHT}[align]
    p.text = value
    p.font.name = "Cambria" if serif else "Arial"
    p.font.size = Pt(size)
    p.font.bold = bold
    p.font.color.rgb = rgb(color)
    return shape


def line(x,y,u,v,arrow=False,color=ink,weight=1):
    obj = slide.shapes.add_connector(MSO_CONNECTOR.STRAIGHT,Pt(x),Pt(y),Pt(u),Pt(v))
    obj.line.color.rgb = rgb(color)
    obj.line.width = Pt(weight)
    if arrow:
        end = OxmlElement("a:tailEnd")
        end.set("type","triangle")
        obj.line._get_or_add_ln().append(end)


def page(title):
    global slide
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    text(32,11,840,39,title,23,True,"left",serif=True)
    line(32,55,868,55,color=blue,weight=1.2)


def footer(a,b):
    line(32,474,868,474,color=gray,weight=.7)
    text(32,481,840,22,a,13,False,"left",serif=True)
    text(32,504,840,21,b,11,False,"left",gray)


def chart(x,y,w,h,labels,values,unit,lo,hi,step,fmt,highlight=None):
    data = CategoryChartData()
    data.categories = labels
    data.add_series(unit,values,number_format=fmt)
    obj = slide.shapes.add_chart(XL_CHART_TYPE.COLUMN_CLUSTERED,Pt(x),Pt(y),Pt(w),Pt(h),data)
    obj.name = unit
    c = obj.chart
    c.has_legend = False
    c.has_title = False
    c.font.name = "Arial"
    c.font.size = Pt(11)
    for axis in (c.category_axis,c.value_axis):
        axis.tick_labels.font.size = Pt(11)
        axis.tick_labels.font.color.rgb = rgb(ink)
        axis.format.line.color.rgb = rgb(gray)
        axis.format.line.width = Pt(.65)
    c.category_axis.tick_label_position = XL_TICK_LABEL_POSITION.LOW
    a = c.value_axis
    a.minimum_scale,a.maximum_scale,a.major_unit = lo,hi,step
    a.has_major_gridlines = True
    a.major_gridlines.format.line.color.rgb = rgb(light)
    a.major_gridlines.format.line.width = Pt(.55)
    c.plots[0].gap_width = 75
    c.plots[0].has_data_labels = True
    dl = c.plots[0].data_labels
    dl.position = XL_LABEL_POSITION.OUTSIDE_END
    dl.number_format = fmt
    dl.font.size = Pt(11)
    dl.font.color.rgb = rgb(ink)
    for i,pt in enumerate(c.series[0].points):
        pt.format.fill.solid()
        pt.format.fill.fore_color.rgb = rgb(blue if highlight in (None,i) else "89969F")
        pt.format.line.fill.background()


page("Evrişim katmanlarındaki özellik haritaları ve sınıf skorları")
with np.load(root/"tests/vectors/mnist100.npz") as v:
    idx = int(np.flatnonzero(v["index"]==0)[0])
    row = next(r for r in logs[2]["rows"] if r["index"]==0)
    np.testing.assert_array_equal(row["logits"],v["logits"][idx])
    for name,label,cx,cols in [
        ("input","Giriş",90,1),("conv1","Evrişim 1",229,2),
        ("pool1","Havuzlama 1",369,2),("conv2","Evrişim 2",548,4),
        ("pool2","Havuzlama 2",762,4)]:
        maps = v[name][idx]
        text(cx-65,66,130,20,label,14,True)
        text(cx-70,87,140,18," × ".join(map(str,maps.shape)),12,color=gray)
        side = {1:98,2:48,4:47}[cols]
        for k,m in enumerate(maps):
            im = Image.fromarray(np.rint(m.astype(float)*255/127).astype("uint8"))
            buf = BytesIO()
            im.resize((side*10,side*10),Image.Resampling.NEAREST).save(buf,"PNG")
            x = cx-(cols*(side+4)-4)/2+(k%cols)*(side+4)
            pic = slide.shapes.add_picture(buf,Pt(x),Pt(114+(k//cols)*(side+4)),Pt(side),Pt(side))
            pic.name = f"{name} / {k+1}"
            pic.line.color.rgb = rgb(gray)
            pic.line.width = Pt(.4)
text(32,219,836,25,"(a)  Python INT8 referansı. Her kare bir kanalı gösterir. Siyah 0, beyaz 127 değerine karşılık gelir.",13,serif=True)
chart(36,250,827,188,list("0123456789"),row["logits"],"Sınıf skoru (INT32)",-50000,30000,20000,"0",7)
text(32,439,836,25,"(b)  FPGA çıkışındaki INT32 skorları. Yatay eksen rakam sınıfını gösterir.",13,serif=True)
footer("Şekil 1. MNIST test kümesinin ilk görüntüsü için en yüksek skor 7 sınıfına aittir (20 903).",
       "Kaynaklar  •  MNIST, Y. LeCun ve C. Cortes (CC BY-SA 3.0)   ·   mnist100.npz   ·   v2_mac8.json, örnek 0")


def block(x,y,w,label,sub,focus=False):
    r = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE,Pt(x),Pt(y),Pt(w),Pt(57))
    r.name = label
    r.shadow.inherit = False
    r.fill.solid()
    r.fill.fore_color.rgb = rgb("EDF3F6" if focus else "FFFFFF")
    r.line.color.rgb = rgb(blue if focus else ink)
    r.line.width = Pt(1)
    text(x,y+6,w,22,label,14,True)
    text(x,y+29,w,20,sub,11.5,color=gray)


page("INT8 hızlandırıcısının veri yolu")
text(32,65,836,23,"Denetleyici (inference_ctrl)",14,True,"left",blue)
text(32,90,836,22,"Evrişim 1   →   Havuzlama 1   →   Evrişim 2   →   Havuzlama 2   →   Tam bağlantılı katman   →   Sınıf seçimi",13,align="left")
line(32,124,868,124,color=light)
block(34,151,139,"UART RX","Giriş ve CRC")
block(240,151,146,"Banka A","Giriş / havuzlama")
block(462,151,157,"MAC dizisi","1, 4 veya 8 birim",True)
block(701,151,165,"Parametre ROM’u","Ağırlık ve bias")
block(34,266,139,"Havuzlama","2 × 2 maksimum")
block(240,266,146,"Banka B","Evrişim çıktısı")
block(462,266,157,"Yeniden nicemleme","INT8 ve ReLU",True)
block(701,266,165,"Sınıf skorları","10 × INT32")
block(701,387,165,"Argmax","Sınıf indeksi")
block(240,387,146,"UART TX","Sonuç paketi")
for y,pairs in [(179,[(173,240),(386,462),(701,619)]),(294,[(462,386),(240,173)]),(415,[(701,386)])]:
    for x,u in pairs:
        line(x,y,u,y,True)
for x in (206,424):
    text(x-33,152,66,20,"INT8",10.5,color=gray)
line(104,266,104,236)
line(104,236,312,236)
line(312,236,312,208,True)
text(130,239,160,19,"A’ya geri yazma",11,color=gray)
line(530,208,530,266,True)
text(452,224,71,21,"Evrişim",11,color=gray)
line(595,208,595,235)
line(595,235,783,235)
line(783,235,783,266,True)
text(600,211,180,21,"Tam bağlantılı katman",11,color=gray)
line(783,323,783,387,True)
line(731,323,731,355)
line(731,355,312,355)
line(312,355,312,387,True)
text(452,330,167,21,"10 sınıf skoru",11,color=gray)
text(458,389,166,21,"Sınıf indeksi",11,color=gray)
line(240,415,151,415,True)
text(34,402,108,25,"Bilgisayar",14,True,"left")
footer("Şekil 2. Evrişim ve tam bağlantılı katman aynı çarpma-toplama (MAC) birimlerini kullanır.",
       "Oklar veri akışını gösterir. Okunabilirlik için saat, sıfırlama ve kontrol hatları çizilmemiştir. UART yanıtı çevrim sayısını da içerir.")


page("MAC sayısının gecikme ve kaynak kullanımına etkisi")
s = [log["summary"] for log in logs]
times = [a["cycles"][0]*1000/a["clock_hz"] for a in s]
for i,(name,values,high,step,fmt) in enumerate([
        ("(a)  Çekirdek süresi (ms)",times,3.5,.5,"0.000"),
        ("(b)  DSP kullanımı (%)",[55,60,100],120,20,"0"),
        ("(c)  UART dahil süre (ms)",[a["mean_ms"] for a in s],100,20,"0.00")]):
    text(24+285*i,73,280,24,name,14,True)
    chart(24+285*i,105,280,195,["1 MAC","4 MAC","8 MAC"],values,name,0,high,step,fmt)
cols = [(73,"MAC"),(174,"Çevrim"),(295,"Hızlanma"),(405,"LUT"),(488,"FF"),(584,"BSRAM"),(694,"Fmax (MHz)"),(815,"Görüntü/s")]
line(32,315,868,315)
for x,name in cols:
    text(x-55,317,110,27,name,12,True)
line(32,346,868,346,color=gray,weight=.7)
for i,(lut,ff,ram,freq) in enumerate([(1599,1067,7,42.846),(1856,1186,10,38.538),(2075,1371,6,34.614)]):
    vals = [(1,4,8)[i],s[i]["cycles"][0],f"{times[0]/times[i]:.2f}×",lut,ff,ram,f"{freq:.3f}",f"{s[i]['fps']:.2f}"]
    for (x,_),value in zip(cols,vals):
        text(x-55,347+i*28,110,28,str(value).replace(".",","),13)
line(32,433,868,433)
text(32,439,836,24,"Fmax, yerleştirme ve yönlendirme sonrası tahmindir. Tüm ölçümler 27 MHz saat ve 115200 baud UART ile yapılmıştır.",11.5,align="left",color=gray)
footer("Şekil 3. Sekiz MAC ile çekirdek 3,62 kat hızlandı. Seri iletişim dahil görüntü işleme hızı %3,1 arttı.",
       "Her yapılandırma için aynı 100 görüntü kullanıldı. Kaynaklar  •  Gowin P&R raporları, docs/ip10.md ve results/hardware/*.json")
prs.save(dest)
