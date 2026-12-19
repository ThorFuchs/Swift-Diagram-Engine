#!/usr/bin/env python3
"""Bounded DTCG-style resolution + fragment emission. Not a complete DTCG resolver."""
import json, re, sys, math, copy
from pathlib import Path
from collections import Counter
import csv
import subprocess
import xml.etree.ElementTree as ET
BASE = Path(__file__).resolve().parents[1] / "contracts/design/x07b"
def read(name): return json.loads((BASE/name).read_text())
def require(ok, message):
    if not ok: raise ValueError(message)
def flatten(obj, prefix=""):
    out={}
    for name,value in obj.items():
        require(not name.startswith("$"), "unsupported group metadata in spike")
        require(isinstance(value,dict), "token or group required")
        p=f"{prefix}.{name}" if prefix else name
        if "$value" in value:
            require(set(value)=={"$type","$value"}, "unsupported token fields")
            out[p]=value
        else: out.update(flatten(value,p))
    return out
REF=re.compile(r"^\{([^{}]+)\}$")
def resolve_all(raw):
    cache={}
    def value(x, stack, expected=None):
        if isinstance(x,str) and (m:=REF.fullmatch(x)):
            return token(m.group(1),stack,expected)
        return x
    def token(path, stack=(), expected=None):
        require(path in raw,"missing alias: "+path)
        require(path not in stack,"alias cycle: "+path)
        t=raw[path];kind=t["$type"]
        require(expected is None or expected==kind,"type mismatch: "+path)
        if path in cache:return cache[path]
        v=t["$value"]
        if isinstance(v,str) and REF.fullmatch(v):
            v=value(v,stack+(path,),kind)
        elif kind=="typography":
            require(isinstance(v,dict),"invalid typography")
            types={"fontFamily":"fontFamily","fontSize":"dimension","fontWeight":"fontWeight","letterSpacing":"dimension","lineHeight":"number"}
            require(set(v)==set(types),"missing typography component")
            v={k:value(v[k],stack+(path,),ty) for k,ty in types.items()}
            for k,ty in types.items(): validate(ty,v[k])
        validate(kind,v);cache[path]=v;return v
    for p in raw:token(p)
    return cache
def num(x):return type(x) in (int,float) and math.isfinite(x)
def validate(k,v):
    if k=="color":
        require(isinstance(v,dict) and set(v)=={"colorSpace","components","alpha"} and v["colorSpace"]=="srgb" and isinstance(v["components"],list) and len(v["components"])==3 and all(num(x) and 0<=x<=1 for x in v["components"]+[v["alpha"]]),"invalid sRGB")
    elif k=="dimension":
        require(isinstance(v,dict) and set(v)=={"value","unit"} and v["unit"]=="px" and num(v["value"]) and v["value"]>=0,"only nonnegative finite px in spike")
    elif k=="fontFamily":require(isinstance(v,str) and re.fullmatch(r"[A-Za-z0-9 -]+",v),"unsupported font name")
    elif k=="fontWeight":require(type(v)==int and 1<=v<=1000,"bad weight")
    elif k=="number":require(num(v),"bad number")
    elif k=="strokeStyle":require(v in ("solid","dashed","dotted"),"unsupported stroke")
    elif k=="typography":require(isinstance(v,dict),"bad typography")
    else: raise ValueError("unsupported token type: "+k)
def resolve(doc,context):
    all_tokens={}
    require(set(context)=={"theme"},"explicit theme required")
    for item in doc["resolutionOrder"]:
        require(set(item)=={"$ref"},"only local set/modifier refs")
        _,g,n=item["$ref"].split("/")
        require(g in ("sets","modifiers"),"invalid resolver target")
        entry=doc[g][n]
        if g=="sets":sources=entry["sources"]
        else:
            require(n in context and context[n] in entry["contexts"],"unknown context")
            sources=entry["contexts"][context[n]]
        for source in sources:
            for path,t in flatten(source).items():
                require(path not in all_tokens or all_tokens[path]["$type"]==t["$type"],"type-changing override")
                all_tokens[path]=t
    return resolve_all(all_tokens)
def color(v):
    require(v["alpha"]==1,"fragment adapter supports opaque color only")
    return "#"+"".join(f"{round(c*255):02X}" for c in v["components"])
def emit(tokens,binding):
    b=binding["roleBindings"];get=lambda role:tokens[b[role]]
    bg,fg,fill,line=map(lambda k:color(get(k)),["background","labelColor","areaFill","stroke"])
    typ=get("label");font=typ["fontFamily"];px=typ["fontSize"]["value"];w=get("strokeWidth")["value"];pt=px*72/96;wp=w*72/96
    palette=[color(tokens[t]) for t in binding["palette"]["categorical"]]
    require(typ["fontWeight"]==400 and typ["letterSpacing"]["value"]==0 and typ["lineHeight"]==1.25,"only fixture typography subset")
    label={"fontFamily":font,"fontSize":px,"color":fg}
    # Each native target is an illustrative fragment, not a fully validated chart. Explicit gaps in receipt.
    return {
     "plot":{"plotStyle":{"background":bg,"fontFamily":font,"fontSize":f"{px}px","color":fg},"textMark":{"fontFamily":font,"fontSize":px,"fill":fg},"areaMark":{"fill":fill,"stroke":line,"strokeWidth":w},"colorScale":{"range":palette}},
     "vega-lite":{"background":bg,"config":{"font":font,"axis":{"labelFont":font,"labelFontSize":px,"labelColor":fg},"legend":{"labelFont":font,"labelFontSize":px,"labelColor":fg},"mark":{"fill":fill,"stroke":line,"strokeWidth":w},"range":{"category":palette}}},
     "echarts":{"backgroundColor":bg,"textStyle":label,"xAxis":{"axisLabel":label},"legend":{"textStyle":label},"color":palette,"seriesItemStyle":{"color":fill,"borderColor":line,"borderWidth":w},"seriesLineStyle":{"color":line,"width":w}},
     "antv-g2":{"viewStyle":{"viewFill":bg},"axis":{"x":{"labelFontFamily":font,"labelFontSize":px,"labelFill":fg}},"markStyle":{"fill":fill,"stroke":line,"lineWidth":w},"scale":{"color":{"range":palette}}},
     "mermaid":{"theme":"base","themeVariables":{"background":bg,"fontFamily":font,"fontSize":f"{px}px","primaryColor":fill,"primaryTextColor":fg,"primaryBorderColor":line,"lineColor":line},"classDefCandidate":f"fill:{fill},stroke:{line},stroke-width:{w}px,color:{fg},font-size:{px}px"},
     "plantuml":{"styleBlockCandidate":f"<style>\nroot {{\n  BackGroundColor {bg}\n  FontName {font}\n  FontSize {px}\n  FontColor {fg}\n  LineColor {line}\n  LineThickness {w}\n}}\n</style>","elementFillCandidate":fill,"fontSizePolicy":"candidate engine logical units; physical units not admitted"},
     "graphviz":{"dot":f'digraph G {{ graph [bgcolor="{bg}",fontname="{font}",fontsize={pt}]; node [style=filled,fillcolor="{fill}",color="{line}",penwidth={wp},fontname="{font}",fontsize={pt},fontcolor="{fg}"]; edge [color="{line}",penwidth={wp},fontname="{font}",fontsize={pt},fontcolor="{fg}"]; A [label="Design"]; B [label="Render"]; A -> B [label="next"]; }}'},
     "temporal-graphics":{"paper":bg,"ink":fg,"accent":fill,"rule":line,"candidateTokenMap":{"dayLabel":{"font":font,"logicalPx":px},"strokeLogicalPx":w}},
     "cartography":{"candidateRoleMap":{"background":bg,"landFill":fill,"boundaryStroke":line,"boundaryWidthLogicalPx":w,"labelFont":{"family":font,"logicalPx":px,"color":fg}}},
     "color-graphics":{"candidateRoleMap":{"background":bg,"swatchBorder":line,"caption":{"family":font,"logicalPx":px,"color":fg},"decorativeAccent":fill},"sourceColorMutation":False}
    }
def main():
    doc=read("resolver.json");b=read("bindings.json")
    with (BASE/"matrix.tsv").open() as f: rows=list(csv.DictReader(f,delimiter="\t"))
    require(len(rows)==10 and len(rows[0])==16,"matrix census")
    require(all(None not in r and all(re.match(r"^[NBCPA]: ",v) for k,v in r.items() if k not in ("engine","status")) for r in rows),"matrix status")
    results={}
    for theme in ("editorial","midnight"):
        tokens=resolve(doc,{"theme":theme})
        for role in b["typographyRoles"]:require(tokens[role]==tokens["semantic.label.typography"],"component typography mismatch")
        results[theme]={"resolvedRoleValues":{k:tokens[p] for k,p in b["roleBindings"].items()},"candidateFragments":emit(tokens,b)}
        require(set(results[theme]["candidateFragments"])=={r["engine"] for r in rows},"engine census")
    require(results["editorial"]["resolvedRoleValues"]["background"]!=results["midnight"]["resolvedRoleValues"]["background"],"theme unchanged")
    require(results["editorial"]["resolvedRoleValues"]["label"]==results["midnight"]["resolvedRoleValues"]["label"],"theme changed typography")
    require('fontsize=12.0' in results["editorial"]["candidateFragments"]["graphviz"]["dot"],"point conversion")
    for theme in results:require(not results[theme]["candidateFragments"]["color-graphics"]["sourceColorMutation"],"source colors changed")
    bad=[
     {"a":{"$type":"color","$value":"{b}"}},
     {"a":{"$type":"color","$value":"{b}"},"b":{"$type":"color","$value":"{a}"}},
     {"a":{"$type":"color","$value":"{b}"},"b":{"$type":"number","$value":2}},
     {"a":{"$type":"dimension","$value":{"value":2,"unit":"rem"}}},
     {"a":{"$type":"color","$value":{"colorSpace":"srgb","components":[2,0,0],"alpha":1}}}
    ]
    n=0
    for raw in bad:
        try:resolve_all(raw)
        except ValueError:n+=1
        else:raise AssertionError("invalid input accepted")
    try:resolve(doc,{"theme":"unknown"})
    except ValueError:n+=1
    else:raise AssertionError("invalid theme accepted")
    output={"status":"PASS_BOUNDED_TOKEN_RESOLUTION_AND_CANDIDATE_FRAGMENT_EMISSION_ONLY","engines":10,"categories":14,"themeContexts":2,"candidateFragments":20,"negativeCasesRejected":n,"runtimeAdmission":False,"note":"No full DTCG conformance claim; unsupported fields/units/composites and per-engine style losses require future capability qualification. Stock Graphviz test separate.","results":results}
    output["coverageBoundary"]={"mapped":"Subset of font family/size/color, area fill, stroke and background; engine-specific fragment paths only","notEmitted":["typography.lineHeight","typography.letterSpacing","typography.fontWeight (normal fixture default is not an explicit native binding)","component role-specific distinct typography beyond sample label","full opacity, dash, shadow, gradient, spacing, radius coverage"],"paletteCandidates":["plot","vega-lite","echarts","antv-g2"],"unqualified":["native option grammar validation","actual fonts and renderer metrics","wrapper theme lock precedence","per-profile unsupported style diagnostic","render-level color equivalence"],"policy":"All unapplied requested properties remain unqualified; no silent runtime acceptance. Color swatch ID/value changes prohibited."}
    if "--stock-dot" in sys.argv:
        checks=[]
        for theme,result in results.items():
            fragment=result["candidateFragments"]["graphviz"]["dot"]
            svg=subprocess.run(["dot","-Tsvg"],input=fragment,text=True,capture_output=True,check=True)
            root=ET.fromstring(svg.stdout); ns={"x":"http://www.w3.org/2000/svg"}
            labels=root.findall(".//x:text",ns)
            require(len(labels)==3 and all(e.attrib.get("font-size")=="12.00" and e.attrib.get("font-family")=="Liberation Sans" for e in labels),"DOT font attribute mismatch")
            require(all(e.attrib.get("fill","").lower()==color(result["resolvedRoleValues"]["labelColor"]).lower() for e in labels),"DOT text color mismatch")
            shapes=root.findall(".//x:ellipse",ns)
            require(len(shapes)==2 and all(e.attrib.get("fill","").lower()==color(result["resolvedRoleValues"]["areaFill"]).lower() for e in shapes),"DOT node color mismatch")
            checks.append({"theme":theme,"labels":len(labels),"nodes":len(shapes),"fontSizePt":"12.00","fontFamily":"Liberation Sans","status":"PASS_STOCK_DOT_SVG_ATTRIBUTES_ONLY"})
        output["stockGraphvizCheck"]={"version":subprocess.run(["dot","-V"],capture_output=True,text=True,check=True).stderr.strip(),"checks":checks,"notSwiftGraphViz":True}
    print(json.dumps(output,indent=2))
if __name__=="__main__":main()
