# Fase 16 · Vale dos Marchadores

O piloto v0.2.0 parte do commit `91da48884244c1a0dd44185b66dc4055eb5bdd2f` da tag `v0.1.0-remote-foundation`. A fatia de 384 × 384 studs conecta o haras, a vila, a pista, a pastagem, os campos selvagens e seis lotes. O place do Rojo contém os scripts. O servidor gera o cenário durante **Play** no Studio, usando a seed **72151**.

## Matriz das 22 funcionalidades

**Testada remotamente** indica evidência Luau do domínio ou do contrato. **Implementada** indica adaptador que ainda depende de execução na engine. **Bloqueada** indica operação desativada por padrão. Nenhuma linha tem aprovação física no Studio. As referências a suítes abaixo correspondem aos nomes dos arquivos em `tests/`.

| Funcionalidade | Estado | Código e evidência remota | Validação restante |
| --- | --- | --- | --- |
| Terreno | Testada remotamente | [Vale](../src/shared/world/Vale.luau), [ValeService](../src/server/world/ValeService.luau) e `Phase16World`. Seed, relevo e bases niveladas | Tempo de geração, voxels e declives na engine |
| Vegetação | Testada remotamente | `Vale` e `Phase16World`. Densidade, inclinação, margem e faixa livre | Distribuição visual, colisão de troncos e streaming |
| Rios e lagos | Testada remotamente | `Vale` e `Phase16World`. Lago, leito e cobertura da ponte | Nível real dos voxels, travessia e bloqueio da montaria na água |
| Estradas e trilhas | Testada remotamente | `Vale`, `ValeService` e `Phase16World`. Traçado, platôs e acessos à ponte | Percorrer todas as conexões a pé e a cavalo |
| Dia e noite | Testada remotamente | [WorldTime](../src/shared/world/WorldTime.luau), `ClockService`, `Environment` e `Phase16World`. Âncora e fechamento de ciclo | Sincronização entre clientes e iluminação na engine |
| Clima | Testada remotamente | `WorldTime`, `Environment` e `Phase16World`. Seis estados, pesos regionais e transição | Efeitos visuais, alternância por região física e áudio. O relógio do piloto usa a região Campos |
| Baias | Testada remotamente | `ValeService`, [PilotRules](../src/shared/world/PilotRules.luau), `Phase16World` e `PropertyManagement`. Três vagas cobertas e nove externas, sem compartilhamento do ponto inicial | Porta, passagem e relação entre a baia inicial física e alocação persistente de cada cavalo |
| Propriedades | Testada remotamente | [PilotService](../src/server/world/PilotService.luau), `PropertyManagement` e `Phase16World`. Seis lotes de sessão, expansão lógica e reconstrução dos objetos | Compra e expansão no fluxo físico, visuais de instalações lógicas e visita autorizada |
| Personalização do haras | Testada remotamente | [BuildingPlan](../src/shared/world/BuildingPlan.luau), `PilotProfiles`, `WorldClient` e `Phase16World`. Grade, rotação, custo, colisão lógica e restauração | Prévia e colisão física. O catálogo cobre sete categorias, com abrigo no lugar de uma baia fechada |
| Armazenamento de alimentos | Testada remotamente | `PlayerActions`, `PropertyManagement`, `Inventory` e `HorseCare`. Depósito, retirada e consumo do estoque | Fluxo comerciante → depósito → alimentação e mensagens de erro |
| Montaria | Testada remotamente | [PilotMountService](../src/server/world/PilotMountService.luau), `MountState`, `VisualContracts` e `Phase16World`. Reserva, saída e comandos limitados | Modelo provisório, colisão, estabilidade, desconexão e salto. Os andamentos são estados lógicos |
| Câmera | Implementada | [WorldClient](../src/client/world/WorldClient.luau). Câmera nativa Roblox com transição de distância e altura | Clipping, suavização e restauração em respawn. Sensibilidade pelo Roblox |
| Controles | Implementada | `WorldClient` e `PilotInput`. Mouse, teclado, comandos de toque e joystick nativo | Dispositivos, chat e menu, sensibilidade e remapeamento. Salto aguarda validação |
| NPCs comerciantes | Testada remotamente | `PilotService`, `InterfaceService`, `Economy` e `PersistenceIntegration`. Catálogo e transações do domínio | Proximidade, estoque e compra de Brisa pelo piloto. Diálogo inicial via prompt e catálogo |
| Captura | Bloqueada | `PilotService`, `CaptureService`, `WildEncounters` e `Phase16World`. Reserva, linha de visão e gate do transporte | QA isolado, concorrência, fuga e retorno. Liberar só com evidência física |
| Treinamento | Testada remotamente | `PilotService`, `PilotRules`, `HorseTraining` e `Phase16World`. Duração, elegibilidade, deslocamento, velocidade e marcha do piloto | Validar pista, telemetria e recompensas por atividade no Studio |
| Menu | Testada remotamente | `InterfaceApp`, `InterfaceController` e `InterfaceExperience`. Jogar, Continuar, acessibilidade, versão e recuperação | Fluxo completo e legibilidade em telas reais |
| Personagem | Testada remotamente | [PilotProfiles](../src/shared/world/PilotProfiles.luau), `WorldClient` e `Phase16World`. Quatro nomes predefinidos, três aparências e migração | Escala e roupas dos avatares R6/R15, respawn e restauração em Studio |
| HUD da montaria | Implementada | `WorldClient` e `PilotMountService`. Nome, andamento, velocidade, energia, saúde e comandos por contexto | Layout no touch e coerência visual sob latência |
| Inventário | Testada remotamente | `InterfaceService`, `Inventory` e `InterfaceExperience`. Categorias, capacidade, seleção, confirmação e erro | Conferir atualização após compra, depósito e ações atrasadas |
| Ficha animal | Testada remotamente | `InterfaceService`, `HorseRegistry`, `VisualService` e `InterfaceExperience`. Projeção do registro e do treino | Conferir campos, histórico e identificação do modelo provisório |
| Saúde e genética | Testada remotamente | `InterfaceService`, `HorseCare` e `Breeding`. Projeções de estado temporário, pelagem, linhagem e reprodução | Legibilidade e alterações depois de manejo e treino |

## Arquitetura, segurança e recuperação

- `src/shared/world` contém coordenadas e regras puras. `src/server/world` concentra terreno, relógio, interação espacial e montaria. `src/client/world` apresenta ambiente, HUD, entrada, prévia de decoração e câmera. O `PlayerLifecycle` conecta o piloto ao gateway e ao conjunto de serviços existente.
- O terreno faz leitura prévia dos voxels do volume reservado e recusa construções consultáveis preexistentes. Se uma escrita falhar no meio, o marcador permanece incompleto e o servidor recusa gerar por cima. Feche o **Play** e reabra o place local limpo. A build não grava `Terrain` antecipadamente no arquivo. Nas sessões subsequentes o servidor gera uma única vez por início, sem trabalho por ingresso.
- A identidade de domínio continua derivada do `Player` autenticado. Em sessão local do piloto em memória, o servidor mapeia IDs sintéticos negativos em uma faixa reservada e reconverte apenas para encontrar o objeto `Player`. O DataStore de teste e os demais ambientes exigem IDs positivos. Os IDs de terrenos são exclusivos dentro do servidor. A identidade persistente é a da propriedade do jogador, com um lote de geometria equivalente atribuído na entrada. Jogadores sem lote disponível mantêm o domínio e aguardam uma nova entrada para obter lote.
- O gateway existente mantém versões, rate limiting e recibos. O servidor escolhe custos, catálogo e faixa de distância de transação. Montaria usa reserva do `MountState`, vetores limitados, velocidade do servidor, validação de chão e obstáculos, saída segura, estado do personagem e tempo de validade do comando. O placeholder usa partes ancoradas e vínculo pelo ID do registro. Os contratos 3D permanecem disponíveis para a futura integração.
- O armazenamento padrão está em memória, inclusive para captura QA. `WorldSnapshots` aceita perfis anteriores sem a seção `pilot`; a seção guarda escolhas de avatar, peças e aquisição da oferta de cavalo. Alterações esperam o mecanismo de recibos e consolidação do agregado existente. Uma falha inesperada durante a transação utiliza o bloqueio do agregado. O ensaio em memória não prova persistência entre servidores. O modo DataStore segue o [namespace isolado de teste](persistencia-seguranca.md).
- O treinamento reutiliza duração, requisitos e cálculo de XP. O servidor pede presença de cavalo e jogador na pista, amostra distância plausível e exige, conforme a atividade, estado montado, velocidade ou marcha selecionada. A duração continua exigida pelo domínio. Se a conexão cair, a sessão de treino persistida pode ser cancelada, pois a amostra espacial da tentativa pertence à sessão corrente. Não há avaliação biomecânica.
- Captura espacial, comércio bilateral e premiação a partir do cliente permanecem indisponíveis por padrão. A captura aparece apenas com `EquestrianCaptureQA=true` em Studio com memória. O teste de dois clientes deve confirmar simultaneidade, desconexão, distância e bloqueio de mutações repetidas antes de avaliar seu lançamento.

## Orçamento e direção visual

O gerador usa voxels de 4 studs em blocos de 32, até 190 marcadores de vegetação, três comerciantes, seis lotes com até 24 objetos de decoração cada e até doze cavalos de montaria provisórios. A captura QA mantém até dois encontros visuais. A simulação de montaria limita o passo em aproximadamente 20 Hz, a entrada do cliente em aproximadamente nove envios por segundo e a cena de captura em aproximadamente uma atualização a cada dois segundos. O clima replica mudanças por atributos. As partículas são locais e reduzidas no toque. A configuração Rojo ativa streaming. FPS, memória, tráfego, latência e custo de startup do mapa ainda precisam de medição no Studio.

| Referência pública | Uso e licença |
| --- | --- |
| [LCS: EQuest](https://www.roblox.com/games/75178747054941/LCS-EQuest) e [Wild Horse Islands](https://www.roblox.com/games/6989310863/Wild-Horse-Islands) | Realismo equestre e motivação para explorar. Conteúdo de terceiros observado como referência, sem licença de reutilização assumida |
| [ABCCMM](https://www.abccmm.org.br/) | Contexto de criação e eventos de Mangalarga Marchador. Material de referência, sem imagens, plantas ou marcas incorporadas |
| [Interface Roblox](https://create.roblox.com/docs/ui) e [streaming](https://create.roblox.com/docs/workspace/streaming) | Referência técnica de interface, áreas seguras e carregamento |
| [Farming Simulator](https://www.farming-simulator.com/about.php?lang=en&country=us&platform=pc) | Referência de organização rural e fluxo de trabalho. Arte proprietária consultada como referência |
| [Terreno Roblox](https://create.roblox.com/docs/reference/engine/classes/Terrain) | APIs, materiais integrados e água. A partícula usa a textura padrão distribuída pelo Roblox em `rbxasset://` |

A composição original adota madeira, paredes claras, coberturas terrosas e piquetes ligados por trilhas, com referências gerais ao interior brasileiro. A pesquisa sobre uma paisagem específica de Minas Gerais não foi confirmada a tempo de orientar uma reprodução regional. Cenário, obstáculos, personagens comerciantes e o cavalo de teste foram construídos com primitivas e materiais Roblox. A fase mantém a produção definitiva da Aurora suspensa.

## Evidência reproduzível

Execute a [automação existente](../scripts/verify.py) e consulte [o roteiro do Studio](teste-studio-fase16.md). Os logs são gerados em `build/audit/`, incluindo `resultados.json`, `coverage.out` por suíte, testes avulsos, análise, compilação, sourcemap e build. O benchmark mede o agregado existente no Luau CLI. O fixture Blender confirma o pipeline técnico sintético da Etapa 14.

| Verificação | Resultado remoto |
| --- | --- |
| Luau CLI 0.749 | 335 testes em 14 suítes, com 317 regressões e 18 casos novos |
| Cobertura de linhas instrumentadas | 6.353 de 6.418 em 42 módulos `src` carregados, sem contar adaptadores Roblox fora da CLI |
| Simulações Luau | Cinco aprovadas, para captura, competições, economia, propriedades e treinamento |
| Análise e compilação | `luau-analyze` em módulos puros, testes e scripts. Luau LSP 1.70.1 com tipos Roblox. 98 arquivos compilados |
| Rojo 7.7.1 | Build e sourcemap aprovados. 72 scripts mapeados. Place binário gerado para revisão local |
| Documentação e Git | 29 documentos verificados para links relativos. `git diff --check` aprovado |
| Blender 4.3.2 | Ensaio FBX sintético e inspeção aprovados |
| Benchmark CLI | A amostra de 30 perfis e 85 cavalos registrou cerca de 602 kB, com medianas de 0,26 ms para snapshot, 1,46 ms para validação e 3,16 ms para painéis e agenda na execução inicial do incremento. FPS e tráfego Roblox permanecem pendentes |

[Place local do Vale](../artifacts/EquestrianWorld-Vale.rbxl) gerado com `rojo build default.project.json -o artifacts/EquestrianWorld-Vale.rbxl`. SHA-256 `709641cf3fa33f3fc04785fe3b73841d463be7ae472aea548d70fcec7aa8abab`.
