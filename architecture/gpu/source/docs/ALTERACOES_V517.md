# V5.17.0 — Plano executado e validação pendente

## Alterações

- DE2i150_GPU_Top e novo Boot_Mode_Select: SW16 sincronizado em dois estágios, amostrado uma vez após espera de 8 ciclos do clock GPU; modo travado até reset. Pino C30, 2.5 V (manual DE2i-150, tabela 3-4: https://www.secs.oakland.edu/~llamocca/Tutorials/Emb_Intel/Documentation/DE2i-150_FPGA_User_Manual.pdf). Não é debounce mecânico: estabilize antes do reset. SDC exclui apenas o caminho assíncrono ao primeiro estágio; STA verifica etapas internas.
- Asset_Bootloader: aguarda modo válido, seleciona base 0x100000 ou 0x400000 e valida contagem do catálogo (25/10). Asset_System distribui modo e tamanho carregado.
- Model_Catalog e Model_DMA: limites de ID, de descritores e de faces dependentes do modo; 9024 no catálogo original e 15000 no benchmark; verificação de região carregada no benchmark. Contadores continuam com 14 bits. Mapeamento físico preservado.
- Scene_Controller: navegação circular 25/10, controles globais, repouso e Z=4 na entrada dos benchmarks. Scene_Render_System: separa ID real de endereçamento e ID neutro para efeitos de apresentação (partículas, iluminação específica, animação). Não altera estágios gráficos, controlador/PHY de memória ou streamer.
- Scripts: construtor e auditor independente do BIN, fingerprints, perfil de simulação focado, STA e preparação de arquivos de gravação pareados. SOF antiga retirada do pacote; preserve sua baseline.

## Cinco TBs do fluxo padrão (projetados; ainda não executados)

| TB | Escopo |
|---|---|
| Benchmark_Boot_CDC_TB | Dois endereços Flash, captura de modo, reset, mudança ignorada em operação, rejeição de cabeçalho errado, leitura de retorno com PHY e SSRAM simuladas; fixture curta, não boot integral de 746140 palavras |
| Benchmark_DMA_Stream_TB | Dez descritores reais, 40960 palavras de textura, stream completo de 10K através da fronteira de bancos e 15K no banco seguinte, prefixos dos demais modelos, wrap, rejeição de ID/contagem inválida |
| Benchmark_Scene_TB | Controle de cena, índices até 14999, repouso, velocidade, eixo, navegação 10/25 |
| Model_DMA_Bridge_TB | Regressão do DMA e interface de memória original |
| Scene_Controls_TB | Regressão dos controles de apresentação |

A auditoria offline verifica todos os dados dos dois BINs; não substitui simulação RTL. Testes históricos longos permanecem disponíveis, mas não são acionados pelo perfil padrão. Quartus/TimeQuest precisam aprovar novamente o timing e IO packing; o fechamento da baseline não é garantia de fechamento da candidata.

## Checklist físico após aprovação automatizada

- [ ] Boot SW16=0, navegar pelos 25 modelos, verificar fogueira/partículas, animações articuladas e agradecimento. Conferir HUD e imagem contra baseline.
- [ ] Mudar SW16 sem reset: o catálogo não deve mudar.
- [ ] Reset com SW16=1: navegar IDs 0–9 nos dois sentidos e confirmar repouso, câmera de referência e contagem de faces. Conferir a passagem de 9 para 0 e vice-versa.
- [ ] Em cada benchmark, registrar tempo de renderização no HUD em repouso, FPS e demais métricas disponíveis. Não usar somente FPS limitado pelo VGA como evidência de throughput. Depois medir sob rotação X/Y e retornar à pose por troca de modelo/reset.
- [ ] Verificar ausência de tela preta, falhas de boot, corrupção de textura, travamento, perdas de faces, efeitos especiais indevidos e regressão visual.
- [ ] Reset SW16=0 e verificar que apresentação voltou. Preservar logs e resultados físicos para inserir posteriormente na documentação. Se falhar, restaurar a SOF V516 e o BIN original conforme backup.

Resultado offline atual: PASS_STRUCTURE e PASS_OFFLINE. ModelSim/Quartus indisponíveis no ambiente de preparação; resultados de RTL, timing e placa ainda não existem. A versão é candidata, não release validada.
