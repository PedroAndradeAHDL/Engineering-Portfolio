# ChatVault V1.0.1 — manutenção de compatibilidade local

**Um único executável: `ChatVault.bat`.** Atualização da V1.0 RC1 para reconhecer o segundo formato de respostas, usar IDs nativos, adiar blocos distantes da região percorrida e sinalizar ausência de um interlocutor. Núcleo de captura V0.6.5; JSONs anteriores continuam compatíveis.

## Começar

1. Extraia o ZIP para uma pasta local com permissão de escrita. Execute `ChatVault.bat`.
2. Selecione **1** para instalar/reparar o ambiente (Python 3.10+, preferencialmente 3.13, internet para instalar as dependências e o Chromium). Não exige administrador.
3. Atualize a extensão: selecione **2**, abra `chrome://extensions` remova a extensão antiga (preserve os JSONs baixados; a fila antiga pode ser perdida) e carregue a nova pasta `extensao` sem compactação, somente se permitido pela sua organização. Atualize a página do ChatGPT com F5.
4. No Chrome, capture uma conversa ou monte uma fila. Autorize as origens necessárias à tarefa. O modo supervisionado é o padrão da fila; confirme a primeira mensagem de cada conversa. O modo automático é experimental. Mantenha a janela de captura em primeiro plano se usar recortes.
5. Salve os JSONs brutos da extensão (no lote, o salvamento é automático). No BAT, escolha **3** para um JSON ou **4** para vários (Ctrl/Shift na janela). A conversão roda localmente. Escolha **5** para abrir a biblioteca.
6. Escolha **6** para auditar os arquivos já exportados, sem abrir o navegador. O relatório contém contadores e categorias de falhas, não o texto das conversas.

## Menu

| Opção | Função |
|---|---|
| 1 | Instalar/reparar Python virtual, dependências fixadas e Chromium |
| 2 | Abrir a pasta da extensão e instruções de instalação manual |
| 3 | Processar uma captura JSON bruta e colocar a exportação na biblioteca |
| 4 | Processar várias capturas JSON brutas sequencialmente |
| 5 | Abrir a biblioteca |
| 6 | Verificar integridade local (biblioteca ou pasta de exportação) |
| 7 | Configurar pasta da biblioteca |
| 8 | Diagnóstico: pacote/permissões, regressão Python, comparação entre dois JSONs, testes JavaScript opcionais |
| 0 | Sair |

A biblioteca padrão é `%USERPROFILE%\CHATVAULT_LIBRARY`. A opção 7 muda apenas o destino de futuras exportações, não move arquivos existentes. O arquivo de configuração fica em `%USERPROFILE%\.chatvault_config.json`. A instalação não envia conversas. As capturas não são importadas automaticamente: selecione os arquivos JSON baixados na opção 3/4.

## Arquivos e integridade

Cada conversa tem PDF, HTML, Markdown, mídia e o JSON processado privado. Novas exportações recebem `MANIFEST_EXPORTACAO_SHA256.json` (hash e tamanho de cada arquivo listado). O manifesto não é uma assinatura digital nem prova de autenticidade. A opção 6 detecta alterações, ausências, inconsistências de catálogo, navegação, referências de mídia, ações PDF suspeitas e alguns problemas de HTML. Não executa scripts ou abre links. O relatório distingue `PASS_LOCAL`, `WARN` e `FAIL`.

Exportações antigas continuam utilizáveis: sem manifesto original, recebem aviso `legacy_without_manifest`, não um certificado retroativo. Para uma exportação nova e selada, use os JSONs brutos originais em outra biblioteca (opção 7) ou recapture quando necessário. O catálogo pula exportações reconhecidas; quando existe manifesto e foi detectada alteração, a execução pode criar uma nova revisão em pasta distinta. Não apaga a antiga. Não confunda integridade local com completude da conversa.

## Recuperação e privacidade

- Se a captura parar, preserve o JSON parcial e consulte os avisos. Não ignore a validação da conversa ativa.
- Se houver falha em uma conversão de lote, repita a opção 4 com os mesmos JSONs. O catálogo evita reprocessar as tarefas válidas. Não execute duas instâncias na mesma biblioteca. Se o programa for fechado abruptamente, pode sobrar `.chatvault.lock`; remova-o **somente depois de confirmar que não existe outro processador ativo**.
- A fila do navegador é separada da fila Python. Uma pausa pode permitir que a conversa atual termine; não implica congelar a captura no meio de uma mensagem. A retomada após fechamento pode exigir repetir a conversa atual.
- O HTML bruto, JSON, mídias, PDFs, Markdown, catálogo e nomes das conversas são privados. Os dados são armazenados sem criptografia pelo ChatVault. Não abra SVGs brutos ou HTML contido em JSON; arquivos `.svg.raw` são evidência privada, não documentos para visualização. Leia `documentacao/SEGURANCA.md`.
- Exporte somente conteúdo autorizado, conforme as condições do serviço e as políticas da organização. A versão é para distribuição local, não para publicação na loja. Não tente contornar restrições administrativas.

## Limites

O programa não certifica conteúdos ausentes do DOM, mensagens omitidas pelo serviço, imagens expiradas ou anexos genéricos. Imagens geradas oferecidas apenas como nomes de arquivos podem não ser recuperadas. A confirmação humana do início permanece preferível. O limite atual de mídia é 24 MiB por imagem, 384 MiB por captura e o limite de entrada JSON é 2 GiB. O consumo cumulativo de RAM do Chrome foi deliberadamente preservado.

## Validação da manutenção

Os logs de validação estão em `certificacao/`. Não houve acesso a uma conta real durante os testes locais. O modelo de continuidade é uma heurística baseada em geometria e sobreposição de blocos observados, não certificação absoluta. A ausência de um interlocutor gera aviso mesmo em capturas antigas; uma conversa que legitimamente tenha apenas um interlocutor também receberá esse aviso. Não remova as verificações de escopo para evitar erros de continuidade.

## Teste de campo recomendado

Capture novamente `_Chat_00` em modo individual, automático na detecção de blocos (sem seletores manuais), confirmando o início. Confira se aparecem os dois interlocutores e se não existem duplicações. Depois recapture a conversa que parou em `order_gap`. Preserve os JSONs parciais. Use a opção 3/4 para converter e a opção 6 para auditar. Não é preciso repetir todas as capturas históricas. O modo automático experimental da fila permanece experimental.
