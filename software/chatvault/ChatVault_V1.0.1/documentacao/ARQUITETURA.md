# Arquitetura

Chrome (extensão V1.0.1, núcleo V0.6.5) -> JSON bruto -> processar.py -> conversa_local.json e mídia -> renderizar.py / visual.py -> PDF, HTML, Markdown -> manifesto SHA-256 -> catálogo e biblioteca.

- `ChatVault.bat`: único lançador Windows de uso cotidiano.
- `central.py`: menu backend, seleção de arquivos, configuração e diagnóstico.
- `exportar_lote.py`: processamento em fila local, catálogo, deduplicação e bloqueio de instância.
- `exportar_completo.py`: processamento e renderização de uma captura; compatibilidade com JSON processado pelo CLI.
- `integridade.py`: auditoria independente e comparação de JSONs; não se comunica com a extensão.
- `security_check.py`: revisão estática delimitada de permissões e chamadas sensíveis.
- `tests/`: regressão histórica e testes de segurança. `certificacao/`: logs sem dados privados.

Manutenção avançada (dentro do ambiente virtual): `python integridade.py CAMINHO_DA_BIBLIOTECA`; `python exportar_completo.py CAMINHO_JSON` permite renderizar uma captura antiga processada. Para auditoria de uma pasta que contém vários documentos use a opção 6 do menu. A opção 8 permite a comparação de duas capturas, por chave observada, sem revelar os textos no relatório. Os arquivos brutos permanecem locais.
