"""Restricted presentation reconstruction. No source CSS rules/scripts are executed."""
import re, base64, hashlib, html
from pathlib import Path
from xml.etree import ElementTree as ET
from bs4 import BeautifulSoup
from markdownify import MarkdownConverter

COLORS={'--color-surface-tertiary':'#e2e8ee','--color-surface-secondary':'#f0f4f7','--color-surface-primary':'#ffffff','--color-border':'#bccbd5','--color-border-subtle':'#dbe3e9','--color-text-secondary':'#52636f','--color-text-prose':'#17232d','--color-text-primary':'#17232d'}
def color(v):
    v=v.strip();m=re.fullmatch(r'var\((--[\w-]+)\)',v)
    if m:return COLORS.get(m[1])
    if re.fullmatch(r'#[0-9a-fA-F]{3,8}|rgba?\(\s*[\d.,%\s]+\)|transparent|currentColor|white|black|none',v):return v
    return None

def bright(v):
    if not v:return False
    if v.lower()=='white':return True
    m=re.fullmatch(r'#([\da-f]{3}|[\da-f]{6})',v,re.I)
    if m:
        h=m[1];h=''.join(x*2 for x in h) if len(h)==3 else h;return min(int(h[i:i+2],16) for i in (0,2,4))>=200
    m=re.fullmatch(r'rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)',v,re.I)
    return bool(m and min(map(int,m.groups()))>=200)

def svg_contrast(raw):
    """Keep original SVG if unsupported. Only adjust light inherited foreground on transparent diagrams."""
    if len(raw)>2_000_000 or b'<!DOCTYPE' in raw.upper() or b'<!ENTITY' in raw.upper():return raw,False
    try:root=ET.fromstring(raw)
    except ET.ParseError:return raw,False
    if root.tag.split('}')[-1]!='svg':return raw,False
    # Root color is inherited by currentColor. Preserve intentional white on opaque dark panels.
    style=root.get('style','');m=re.search(r'(?:^|;)\s*color\s*:\s*([^;]+)',style,re.I)
    old=m[1].strip() if m else root.get('color','')
    if not bright(old):return raw,False
    if m:root.set('style',style[:m.start(1)]+'#17232d'+style[m.end(1):])
    else:root.set('color','#17232d')
    ET.register_namespace('', 'http://www.w3.org/2000/svg')
    return ET.tostring(root,encoding='utf-8'),True

def safe_svg_file(raw):
    """Sanitize standalone Markdown SVG assets: never export active SVG markup."""
    if len(raw)>2_000_000 or b'<!DOCTYPE' in raw.upper() or b'<!ENTITY' in raw.upper():return None
    try:root=ET.fromstring(raw)
    except ET.ParseError:return None
    if root.tag.split('}')[-1]!='svg':return None
    allowed=set('svg g path rect circle ellipse line polyline polygon text tspan defs linearGradient radialGradient stop clipPath mask pattern title desc marker use symbol'.lower().split())
    attrs=set('viewbox width height x y x1 y1 x2 y2 cx cy r rx ry d points transform fill fill-opacity fill-rule stroke stroke-width stroke-opacity stroke-linecap stroke-linejoin stroke-dasharray stroke-dashoffset opacity color text-anchor dominant-baseline alignment-baseline font-size font-weight font-family font-style dx dy offset stop-color stop-opacity gradientunits gradienttransform preserveaspectratio clip-path clip-rule mask id href marker-start marker-mid marker-end markerwidth markerheight refx refy orient markerunits patternunits patterntransform style'.split())
    styles=set('fill fill-opacity fill-rule stroke stroke-width stroke-opacity stroke-linecap stroke-linejoin stroke-dasharray stroke-dashoffset opacity color text-anchor dominant-baseline font-size font-weight font-family font-style stop-color stop-opacity'.split())
    def clean(e):
        for child in list(e):
            if child.tag.split('}')[-1].lower() not in allowed:e.remove(child)
            else:clean(child)
        for attr,value in list(e.attrib.items()):
            name=attr.split('}')[-1].lower();v=value.strip()
            if name=='style':
                clean_style=[]
                for pair in v.split(';'):
                    k,sep,val=pair.partition(':');k=k.strip().lower();val=val.strip()
                    if sep and k in styles and re.fullmatch(r'[a-zA-Z0-9#.,%()\s_+\-]+',val) and not re.search(r'url\s*\(|expression\s*\(',val,re.I):clean_style.append(k+':'+val)
                if clean_style:e.attrib[attr]=';'.join(clean_style)
                else:del e.attrib[attr]
                continue
            if name not in attrs or name.startswith('on') or name in ('src','base') or (name=='href' and not re.fullmatch(r'#[\w.:-]+',v)) or re.search(r'javascript:|data:|https?:|@import|expression\s*\(|\\',v,re.I) or ('url(' in v.lower() and not all(re.fullmatch(r'#[\w.:-]+',q.strip(' \"\'')) for q in re.findall(r'url\(([^)]*)\)',v,re.I))):
                del e.attrib[attr]
    clean(root);ET.register_namespace('', 'http://www.w3.org/2000/svg');return ET.tostring(root,encoding='utf-8')

def component_attrs(x,c):
    comp=x.get('data-d-component') or x.get('data-w-component','');direction=x.get('data-d-direction') or x.get('data-w-direction','');styles={}
    # Limit styling to known presentation properties and strictly parsed values.
    cls=[]
    if comp in {'box','row','col','grid','grid-item','card','divider','spacer','badge','title','caption','label'}:cls.append('cv-'+comp)
    if direction=='row' and comp!='row':cls.append('cv-row')
    for pair in x.get('style','').split(';'):
        k,sep,v=pair.partition(':');k=k.strip().lower();v=v.strip()
        if not sep:continue
        if k in ('background-color','color','background'):
            co=color(v)
            if co and co!='none':styles['background-color' if k=='background' else k]=co
        if k in ('height','width','border-radius') and re.fullmatch(r'\d+(?:\.\d+)?(?:px|%)',v):
            n=float(re.match(r'[\d.]+',v)[0]);
            if (k=='height' and v.endswith('px') and 0<n<=40 and comp=='box') or (k=='width' and v.endswith('%') and n<=100) or (k=='border-radius' and n<=10000):styles[k]=v
        if k=='border' and (v.startswith('1px solid var(--color-border') or re.fullmatch(r'1px solid #[0-9a-fA-F]{3,8}',v)):styles[k]='1px solid #bccbd5'
    if styles.get('height') and not styles.get('background-color'):styles.pop('height')
    if styles.get('height') and (x.get_text(strip=True) or x.find(['svg','img','math','table','pre','p'])):styles.pop('height')
    if styles.get('height') and styles.get('background-color') and comp=='box':cls.append('cv-bar');c['graphic_bar_nodes']+=1
    # Theme foreground normalization for known light backgrounds. Avoid bright text on white.
    if bright(styles.get('color')) and (not styles.get('background-color') or bright(styles.get('background-color'))):styles['color']='#17232d'
    if cls:c['graphic_components']+=1
    import html
    return (' class="'+' '.join(cls)+'"' if cls else '')+(' style="'+html.escape(';'.join(k+':'+v for k,v in styles.items()),quote=True)+'"' if styles else '')

EXTRA_CSS='''
body{font-size:10pt;line-height:1.42}header{margin-bottom:12px}p{orphans:2;widows:2}h1,h2,h3,h4,h5,h6,.role{break-after:avoid-page} .role{break-inside:avoid-page}.role + .content{break-before:avoid-page}.user{break-inside:avoid-page}.user .content{white-space:pre-wrap}.user .content pre{white-space:pre-wrap}.message .content > :first-child{margin-top:0}table{font-size:9pt;margin:6px 0 10px;break-inside:auto}thead{display:table-header-group;break-inside:avoid;break-after:avoid}thead tr{break-after:avoid-page}tbody tr{break-inside:avoid-page}td p,th p{margin:0;orphans:1;widows:1}td,th{padding:4px 6px}pre{break-inside:auto;white-space:pre-wrap;overflow-wrap:anywhere;word-break:break-word;orphans:2;widows:2}code{overflow-wrap:anywhere}figure{break-inside:avoid-page}figcaption{break-before:avoid-page}img,svg{break-inside:avoid-page}img{max-height:165mm} .cv-box,.cv-card,.cv-grid,.cv-grid-item,.cv-col{min-width:0}.cv-card{border:1px solid #ccd7df;padding:8px;margin:6px 0;border-radius:5px}.cv-row{display:flex;align-items:baseline;gap:8px;min-width:0;break-inside:avoid-page}.cv-row>*{min-width:0}.cv-row p{margin:3px 0}.cv-spacer{flex:1}.cv-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:6px}.cv-grid-item{break-inside:avoid-page}.cv-divider{border-top:1px solid #dbe3e9;margin:6px 0}.cv-badge{border:1px solid #c4d2db;border-radius:4px;padding:1px 4px;font-size:.85em}.cv-caption,.cv-label{font-size:9pt;color:#52636f}.cv-bar{display:block;break-inside:avoid-page;min-width:0;max-width:100%;margin:0!important}.cv-bar>.cv-bar{margin:0!important}.cv-toc{break-after:page;margin:8px 0}.cv-toc ul{padding-left:18px;columns:2;column-gap:18px}.cv-toc li{break-inside:avoid-page;font-size:9pt}.cv-toc a{text-decoration:none}.cv-toc h2{margin-top:0}.cv-toc a:hover{text-decoration:underline}svg{color:#17232d} .cv-figure{display:block;margin:7px auto} .cv-title{font-weight:600} 
'''

def export_markdown(doc,out):
    s=BeautifulSoup(doc,'html.parser');body=s.body;assets=out/'midia';n=0
    for tag in body.select('.cv-toc'):tag.decompose()
    for tag in body.find_all('img'):
        m=re.fullmatch(r'data:(image/[\w.+-]+);base64,([A-Za-z0-9+/=]+)',tag.get('src',''))
        if not m:continue
        raw=base64.b64decode(m[2],validate=True);from processar import MIMES
        ext=MIMES.get(m[1]);
        if not ext:continue
        if ext=='.svg':
            raw=safe_svg_file(raw)
            if raw is None:tag.replace_with(s.new_string('[Diagrama SVG não exportado no Markdown]'));continue
        assets.mkdir(exist_ok=True);name=hashlib.sha256(raw).hexdigest()+ext;(assets/name).write_bytes(raw);tag['src']='midia/'+name;n+=1
    # Save inline diagrams separately, with xmlns for offline viewing.
    for tag in body.find_all('svg'):
        tag['xmlns']='http://www.w3.org/2000/svg'
        # HTML parser lowercases SVG attributes; restore canonical names.
        raw=safe_svg_file(str(tag).replace('viewbox=','viewBox=').replace('preserveaspectratio=','preserveAspectRatio=').encode())
        if raw is None:tag.replace_with(s.new_string('[Diagrama SVG não exportado no Markdown]'));continue
        assets.mkdir(exist_ok=True);name=hashlib.sha256(raw).hexdigest()+'.svg';(assets/name).write_bytes(raw);im=s.new_tag('img',src='midia/'+name,alt='Diagrama');tag.replace_with(im);n+=1
    class Converter(MarkdownConverter):
        def process_text(self,el,parent_tags=None):
            text=super().process_text(el,parent_tags)
            return text if parent_tags and ('_noformat' in parent_tags or 'pre' in parent_tags) else html.escape(text,quote=False).replace('[',r'\[').replace(']',r'\]')
        def convert_a(self,el,text,parent_tags):
            href=el.get('href')
            if href:el['href']=href.replace('(','%28').replace(')','%29').replace('<','%3C').replace('>','%3E').replace('\\','%5C')
            return super().convert_a(el,text,parent_tags)
        def convert_math(self,el,text,parent_tags):
            a=el.find('annotation',attrs={'encoding':'application/x-tex'})
            if a and a.get_text(strip=True):
                tex=html.escape(a.get_text(),quote=False);return '\n\n$$\n'+tex+'\n$$\n\n' if el.get('display')=='block' else '$'+tex+'$'
            # MathML remains machine-readable rather than guessing LaTeX.
            return '\n\n'+str(el)+'\n\n'
        def convert_pre(self,el,text,parent_tags):
            raw=el.get_text();longest=max([len(x) for x in re.findall(r'`+',raw)] or [0]);fence='`'*max(3,longest+1);return '\n\n'+fence+'\n'+raw.rstrip('\n')+'\n'+fence+'\n\n'
        def convert_div(self,el,text,parent_tags):
            if 'role' in el.get('class',[]):return '\n\n## '+text.strip()+'\n\n'
            return '\n'+text+'\n' if text.strip() else text
    result=Converter(heading_style='ATX',strip=['style','script']).convert_soup(body)
    (out/'Conversa.md').write_text(result,encoding='utf-8');return n

# SVG charts use an intrinsic aspect ratio and normal flow rather than the source
# responsive wrapper (often 0px high and overflow:visible).
EXTRA_CSS += """.cv-chart-figure{display:block;max-width:100%;margin:8px 0;break-inside:avoid-page;clear:both}.cv-chart-figure>svg{display:block;width:100%;height:auto;max-height:165mm;overflow:hidden}.cv-row:has(.cv-chart-figure),.cv-grid:has(.cv-chart-figure){display:block}.cv-toc{break-after:auto}.cv-toc ul{column-fill:balance}.cv-toc li{margin:1px 0}.user{break-inside:auto}.cv-row:has(table),.cv-row:has(pre){display:block}"""
