"""One operation: process raw capture, render, write metrics-only combined ZIP."""
import argparse,json,sys,zipfile
from pathlib import Path
from processar import process,ROOT
from renderizar import render

def export(source,results=ROOT/'RESULTADOS'):
    data=json.loads(source.read_text(encoding='utf-8-sig'));from_raw=data.get('schema')=='chatvault.capture'
    if data.get('schema')=='chatvault.capture':
        del data
        report,_,target=process(source,results)
        if not report['messages']:raise ValueError('Captura sem mensagens. Consulte o ZIP de diagnostico em RESULTADOS.')
        source=target/'conversa_local.json'
    elif isinstance(data.get('messages'),list) and 'audit' in data:
        target=source.parent;report=data['audit'];del data
    else:raise ValueError('Selecione a captura da extensao ou conversa_local.json')
    print('Processamento concluido. Renderizando PDF, HTML e Markdown...',flush=True)
    c,out,_=render(source)
    combined=out.parent/('RESULTADOS_COMPLETOS_V064_'+out.name+'.zip')
    with zipfile.ZipFile(combined,'w',zipfile.ZIP_DEFLATED) as z:
        # Only fixed, processor-generated metrics; never include chat or media.
        if from_raw and (target/'diagnostico_compartilhavel.json').is_file():
            z.write(target/'diagnostico_compartilhavel.json','diagnostico_compartilhavel.json')
        if from_raw and (target/'scroll_compartilhavel.json').is_file():
            z.write(target/'scroll_compartilhavel.json','scroll_compartilhavel.json')
        z.write(out/'auditoria_renderizacao.json','auditoria_renderizacao.json')
    return c,out,combined

def main():
    p=argparse.ArgumentParser();p.add_argument('source',nargs='?');a=p.parse_args();path=a.source
    if not path:
        try:
            from tkinter import Tk,filedialog
            root=Tk();root.withdraw();root.attributes('-topmost',True);path=filedialog.askopenfilename(title='Selecione CHATVAULT_CAPTURA ou conversa_local.json',filetypes=[('JSON','*.json')]);root.destroy()
        except Exception:path=input('Caminho JSON: ').strip('" ')
    if not path:return 2
    try:
        c,out,z=export(Path(path).resolve());print(json.dumps(c,ensure_ascii=False,indent=2));print('EXPORTACAO PRIVADA:',out);print('ZIP DE METRICAS (revise antes de compartilhar):',z);return 0
    except Exception as e:print('FALHA:',type(e).__name__,str(e));return 1
if __name__=='__main__':sys.exit(main())
