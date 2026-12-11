# Fase 17 · Auditoria e evolução visual do Vale

## Linha de base

A auditoria reproduziu a branch `dev/fase16-mundo-jogavel` no commit `2acd3162e37c339d21da26b0fd3f656327a35d6d`. O PR #17 estava aberto, em rascunho e sem conflito com `main` no commit `91da48884244c1a0dd44185b66dc4055eb5bdd2f`. O manifesto do PR tinha 33 arquivos, incluindo o place. A inspeção abrangeu o diff, os adaptadores do servidor e cliente, o mapa de módulos, os 22 fluxos documentados e o artefato. `git merge-tree --write-tree` simulou a integração sem tocar nas branches remotas. [PR #17](https://github.com/henryxst/EquestrianWorld/pull/17) · [Fase 16](fase16-mundo.md)

Antes das alterações, o verificador reproduziu 335 testes em 14 suítes, cinco simulações, 98 arquivos compilados, cobertura de 6.353/6.418 linhas instrumentadas, Luau LSP, build, sourcemap, links, diff e o ensaio FBX. A seed 72151 gera uma área de 384 × 384 studs para o piloto. O código abre captura espacial somente em QA, no Studio e em memória com a configuração explícita. A verificação independente não encontrou um executável do Roblox Studio no ambiente Linux.

## Implementação e descobertas da auditoria

| Área | Descoberta e alteração | Evidência |
| --- | --- | --- |
| Terreno | A altura original era pouco variada e a água disputava um mesmo voxel com o solo. O novo perfil combina serra, colinas e várzea, calcula transições no entorno de platôs e trilhas e grava solo e água em canais separados | [Vale](../src/shared/world/Vale.luau), [gerador](../src/server/world/ValeService.luau), regressões e cortes |
| Área protegida | A consulta antiga podia omitir peças não consultáveis. O gerador verifica a projeção das peças do Workspace e ambos os canais de ocupação antes de escrever. Um marcador incompleto impede nova geração por cima | [ValeService](../src/server/world/ValeService.luau). A integração precisa ser exercitada no Studio |
| Caminhos | A rota da Fase 16 entrava fora das aberturas de cerca. A revisão alinhou pista e pastagem, abriu conexão com o mirante, lago, fazenda e exposições e preservou os seis lotes e a travessia principal | [Vale](../src/shared/world/Vale.luau) e [teste de conectividade](../tests/Phase17Vale.test.luau) |
| Flora | O limite anterior truncava a grade pela ordem do eixo. A nova seleção determinística usa deslocamento por seed, ranking de candidatos, três tamanhos de árvore, limites de colisão e silhuetas variadas | [Planejamento](../src/shared/world/ValeFlora.luau) e [montagem](../src/server/world/FloraRenderer.luau) |
| Haras e vila | As novas peças compõem telhados, paredes, colunas, madeira, janelas, piso, luzes, cercas e portas. O depósito agora tem entrada que abre o estoque existente. As baias comuns e a porteira validam proximidade, jogador vivo, intervalo e ocupação por personagem ou cavalo provisório | [Implantação](../src/shared/world/RuralLayout.luau), [peças](../src/server/world/RuralPieces.luau) e [estruturas](../src/server/world/RuralBuildings.luau) |
| Ambiente | A configuração acelerada iniciava o relógio em uma fração inadequada do ciclo. Agora o servidor ancora o amanhecer no primeiro quarto do ciclo e publica o clima logo na inicialização. Atmosfera, correção de cor, nuvens, bloom, raios e chuva variam localmente conforme hora, estado, cobertura e qualidade | [Relógio servidor](../src/server/world/ClockService.luau), [perfis](../src/shared/world/ValeEnvironment.luau) e [adaptador cliente](../src/client/world/Environment.luau) |
| Áudio | O catálogo prevê vento, chuva, água, pássaros, ambiente rural, passos e portas. O código de ambiente está preparado para mixagem local das cinco faixas contínuas. O catálogo está vazio e desativado. Passos e portas aguardam fontes e integração de efeitos pontuais | [Catálogo](../src/shared/world/ValeAudioCatalog.luau) |
| Expansão | Mirante, trilha de serra, campos selvagens, lago, fazenda, treinamento e exposições têm pontos acessíveis e sinalização. Fazenda e exposições são reservas para conteúdo futuro. Nenhum serviço de competição foi adicionado | [Configuração geográfica](../src/shared/world/Vale.luau) |

## Integração e riscos

| Fluxo | O que foi conferido remotamente | Validação física e risco restante |
| --- | --- | --- |
| Entrada, carregamento, menu, avatar e spawn | Regressões de transporte, identidade, revisão e projeção. A área de spawn fica fora das construções e as bases do haras estão niveladas | Confirmar streaming de primeiro acesso, respawn e layout de toque |
| Haras, estoque, comércio e alimentação | Depósito abre a rota Haras com validação espacial no servidor. As três lojas reutilizam o mesmo catálogo e as posições dos vendedores. Regressões de inventário, moeda, compras e consumo | Confirmar prompts, compra e recusa à distância, retirada e alimentação a partir do depósito |
| Montaria e exploração | Andamentos, reservas, limpeza de sessão e comandos permanecem no serviço original. A nova rota é seca fora da ponte, passa pelas aberturas e tem uma subida amostrada até 33 studs no mirante | P1. Travessia, declives, bordas da água, câmera, desmontagem e dois clientes no mesmo ambiente Roblox |
| Treinamento, inventário, ficha, saúde e genética | Suítes de treino, projeção, cuidados e reprodução preservadas. A pista mantém a área de atividade e ganha acessos centrais | Confirmar o percurso completo, condição do cavalo, XP e atualização do painel com o mundo ativo |
| Lote e persistência | Os seis lotes têm as mesmas coordenadas e os mesmos limites persistentes. A grade de decoração, o esquema de perfil e as transações permanecem com o domínio existente. Os testes antigos e o teste de integração da grade foram executados | P1. Com dois clientes, validar exclusividade, saída durante ação, realocação e restauração no namespace isolado. O padrão é memória |
| Captura, comércio bilateral e premiação | O gateway continua exigindo a configuração de QA para captura. Teste novo confirma que as rotas sensíveis e mudanças de clima pelo cliente são recusadas | Captura QA, DataStore de teste e competição física exigem ensaios dedicados. A natação equina segue pendente |
| Proteção ambiental e desempenho | A geração usa 144 blocos de 32 × 32 e 4 studs por voxel. Os resultados de orçamento ficam nos atributos do Vale | P1. Confirmar `ReadVoxelChannels`/`WriteVoxelChannels` na engine atual, inclusive recusa de terreno prévio. Medir tempo de geração, pico de memória, FPS e tráfego antes de ampliar |

A porta da baia e a porteira são interações comuns do cenário. A alocação persistente dos animais continua no sistema de propriedades. As baias físicas e as vagas lógicas exigem verificação conjunta no Studio. A fazenda e a infraestrutura de exposições completas permanecem futuras.

## Orçamento e roteiro

- O padrão tem 210 elementos de vegetação, até 780 peças vegetais, 46 troncos com colisão, 85 peças vegetais com sombra, 480 peças rurais de referência, três NPCs, 12 montarias provisórias e dois selvagens apenas em QA. A montagem usa peças ancoradas e streaming, com decoração mantendo 24 peças por lote e seis lotes. A geração registra `ValeGenerationMs`, `ValePlants`, `ValePlantParts` e `ValeRuralParts`.
- Ajustes de diagnóstico no objeto `game` aceitam `EquestrianValePlants` de 48 a 240, `EquestrianValeHorses` de 3 a 12 e `EquestrianValeGenerationBudgetMs` de 1.000 a 15.000. O último aciona aviso quando ultrapassado. A configuração de expansão enumera 1.024, 2.048 e 4.096 studs com crescimento para 1.024, 4.096 e 16.384 blocos, todos desativados.
- Qualidade **Automática**, **Baixa**, **Média** e **Alta** decorre da escolha local, do toque e do teto de qualidade salvo no Roblox. Baixa, média e alta permitem até 28, 66 e 120 partículas por segundo e alteram nuvens, bloom e raios. O ambiente atualiza a cada 0,15 s e usa no máximo uma consulta local de cobertura por ciclo durante chuva com o áudio desativado.
- Abra o [place da Fase 17](../artifacts/EquestrianWorld-Vale-Fase17.rbxl) em **File → Open from File**, clique **Play** e aguarde `Workspace.ValeDosMarchadores` com atributo `Ready`. Use o [roteiro da Fase 16](teste-studio-fase16.md) para o fluxo integrado. Rode primeiro em memória. Depois percorra ponte, trilha do lago, subida da serra, pista e pasto, alternando os perfis e observando a chuva em ambiente aberto e coberto.
- Em uma cópia isolada, teste a recusa sobre um terreno, água ou peça existente com `CanQuery=false`. Em **Server & Clients**, teste a porta com um personagem e um cavalo sobre o vão, a chegada tardia durante o ciclo, o isolamento dos lotes e a replicação das montarias. Repita no emulador móvel. Use a autorização e o namespace do roteiro anterior para qualquer ensaio real de DataStore.

Para construir a partir do código, use `git switch --track origin/dev/fase17-evolucao-visual` depois do clone e `rojo build default.project.json -o build/EquestrianWorld-Vale-Fase17.rbxl` com a pasta `build` criada. O arquivo materializa o terreno durante **Play**. [Comandos de ambiente](primeira-execucao.md)

## Provas de execução

O verificador completo usa Luau CLI 0.749, Luau LSP 1.70.1, Rojo 7.7.1 e Blender 4.3.2. Rode `scripts/verify.py` com as opções de instalações locais descritas na [primeira execução](primeira-execucao.md). Cobertura da CLI e benchmark de domínio medem módulos carregados pelo processo de teste e não incluem FPS, GPU, latência ou desempenho do mundo Roblox.

| Verificação | Resultado |
| --- | --- |
| Luau | 352 testes em 15 suítes. Os 335 casos anteriores foram preservados e 17 casos da Fase 17 passaram |
| Cobertura instrumentada | 6.537/6.602 linhas de 47 módulos carregados. Os adaptadores do Roblox não entram nessa medida |
| Simulações e análise | Cinco simulações, análise de módulos puros e testes, análise Roblox no LSP, 108 arquivos compilados |
| Rojo, documentação e Blender | Build XML e binário, sourcemap com 80 scripts, 31 documentos com links relativos conferidos, `git diff --check` e ensaio FBX sintético |
| Plano de vegetação computado | 210 pontos, 585 peças, 46 colisores e 85 peças com sombra na configuração padrão |
| Benchmark Luau | O cenário de 30 perfis e 85 cavalos segue disponível no verificador. É um benchmark de snapshot, validação e projeções de domínio |
| Place binário | [EquestrianWorld-Vale-Fase17.rbxl](../artifacts/EquestrianWorld-Vale-Fase17.rbxl), SHA-256 `3b9ef58cf68ac873d96784966c2d7e8a4cbc4158153207f46d5cde1072a881cb` |
| Studio e dispositivos | Pendentes, incluindo tempo de geração na engine, FPS, tráfego, colisões, captura e persistência de teste |

O verificador registrou 32 comandos com código de saída zero em `build/audit/resultados.json`. As imagens foram geradas e inspecionadas como prévias técnicas.
