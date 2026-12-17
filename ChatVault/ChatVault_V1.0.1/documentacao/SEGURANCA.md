# Segurança e integridade — V1.0.1

Escopo: revisão estática do código e testes locais de comportamentos específicos. Não é uma certificação formal de segurança, pentest, assinatura de software nem análise independente de dependências.

## Permissões da extensão (Manifest V3, mesmas permissões da V0.7.3)

| Permissão | Motivo |
|---|---|
| activeTab | Injeção iniciada pelo usuário e recorte da aba autorizada |
| scripting | Executar o extrator |
| storage | Guardar a fila e candidatos localmente |
| downloads | Identificar conclusão dos downloads do lote |
| Origem opcional chatgpt.com e chat.openai.com | Navegação e injeção nas conversas selecionadas na fila |
| Origem opcional images.openai.com | Download direto de imagens identificadas |

Não há permissões cookies, history, debugger ou all_urls. O modo individual usa activeTab. As permissões opcionais persistem segundo as regras do Chrome; podem ser revogadas nas configurações da extensão. As verificações de aba, domínio, URL e contêiner foram preservadas; a captura também valida o ID de conversa declarado em novos atributos de mensagem, quando disponível. A seleção de mensagens foi alterada. O serviço de recorte valida aba/janela ativa, origem e geometria; não garante pureza dos pixels em todas as situações. O download pelo service worker de images.openai.com usa credentials omit, sem referer e sem seguir redirecionamentos. O download convencional pode fazer requisições HTTPS para URLs de imagens presentes na conversa (sujeitas às restrições do navegador), usando credenciais normais de mesma origem quando aplicável. Não lê cookies diretamente. O programa não possui servidor próprio de coleta. A instalação precisa acessar fontes públicas de dependências. Links no PDF/HTML podem levar a sites externos quando clicados.

## Processamento e limites de confiança

O renderizador reconstrói HTML por lista de tags/atributos, bloqueia scripts da página e requisições do contexto de renderização e usa CSP restritiva. SVGs embutidos e standalone são reconstruídos/sanitizados; os SVGs brutos são armazenados com extensão .svg.raw. O Markdown escapa HTML literal e colchetes de texto, e usa cercas de código para preformatados. A exibição em visualizadores de Markdown externos depende também da política de segurança desses visualizadores (inclusive renderização LaTeX e links). Use visualizadores confiáveis. O conteúdo bruto não é código confiável; não execute trechos de código das conversas.

A biblioteca e a fila contêm conteúdo privado, IDs, URLs e nomes; não são criptografados pela ferramenta. Não compartilhe pastas completas sem autorização. Os relatórios diagnósticos construídos pelo processador a partir da captura bruta filtram as métricas. Revise sempre antes de enviar. Para JSON processado fornecido por terceiros, o programa não inclui relatórios adjacentes arbitrários no ZIP de métricas. Não há isolamento independente de identidade de conta além da sessão e das verificações de conversa: use perfis/contas autorizados e não troque de conta durante a operação.

## Integridade

SHA-256 e tamanho identificam alterações em relação ao manifesto gerado localmente; não provam autenticidade se o manifesto e os arquivos forem modificados juntos. O auditor examina contagens/IDs das seções, papéis e ordem, marcadores e links PDF, caminhos, hashes de mídias, CSP e sinais de conteúdo ativo; não compara todos os pixels ou o significado de todas as fórmulas. O manifesto de distribuição cobre os arquivos empacotados, excluindo a si próprio e resultados criados depois da instalação. Caminhos absolutos, travessias e links/junctions são rejeitados nas verificações novas. Catálogo escrito atomicamente e bloqueio local contra instâncias cooperantes simultâneas. Não é uma proteção contra processo malicioso com acesso de escrita concorrente ao diretório.

A ausência de um manifesto legado gera aviso. A auditoria não deve apagar, corrigir ou sobrescrever documentos antigos. `PASS_LOCAL` significa apenas que as verificações implementadas passaram. Arquivos e manifestos não são assinados digitalmente. Não existe prova de completude absoluta: o serviço pode omitir dados que nunca foram apresentados.

## Dependências

Versões fixadas em requirements.txt correspondem ao ambiente Python 3.13 usado nos testes locais. O Chromium instalado pelo Playwright acompanha a versão fixada do Playwright. Testes locais usaram Chromium do ambiente Linux. Não houve varredura atualizada de CVEs/SBOM, verificação de assinaturas das distribuições ou testes extensivos do instalador Windows. Atualizações futuras devem ser avaliadas e testadas antes de substituir a baseline. O pacote é para uso local, não foi submetido à Chrome Web Store e não representa autorização contratual para extração automatizada.
