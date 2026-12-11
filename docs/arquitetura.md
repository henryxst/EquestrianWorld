# Arquitetura Roblox

O Rojo mapeia três diretórios para os serviços declarados em [default.project.json](../default.project.json). Os sufixos `.server.luau` e `.client.luau` geram os pontos de entrada. Arquivos `.luau` sem esses sufixos viram ModuleScripts. Os pontos de entrada usam `ProjectInfo` para diagnóstico. O bootstrap cliente abre o Caderno do haras e aguarda as projeções autorizadas do servidor.

| Camada | Responsabilidade |
| --- | --- |
| Servidor | Autorizar ações, manter a ocupação das montarias, controlar estado durável e validar acesso a recursos. |
| Cliente | Capturar intenções, operar câmera e UI, apresentar estados confirmados e sinalizar espera ou recusa. |
| Compartilhada | Tipos, constantes públicas e funções puras que ambos os lados precisarem usar. |
| Workspace | Mapa, colisão e entidades de jogo quando a primeira fatia for implementada. |

## Núcleo de cavalos

O registro em `src/server/horses/HorseRegistry.luau` combina validação de domínio e operações de aplicação em um único módulo Luau puro. O catálogo público em `src/shared/catalog/BreedCatalog.luau` tem um ID estável para o Mangalarga Marchador. O adaptador `HorseRegistryService` conecta o catálogo, o relógio e os GUIDs do Roblox ao registro em memória. A apresentação poderá consumir projeções do registro por meio de contratos de rede futuros. [Referência da ABCCMM](https://www.abccmm.org.br/principal)

| Operação | Contrato |
| --- | --- |
| `create(ownerUserId, profile)` | Recebe dados de criação definidos por código servidor e retorna um registro com ID gerado e estado inicial. Erros de validação e colisões de ID interrompem a operação antes de gravar. |
| `get(ownerUserId, horseId)` | Retorna o cavalo do proprietário informado ou `nil` quando o ID está ausente ou pertence a outro jogador. |
| `list(ownerUserId)` | Retorna uma lista independente dos cavalos daquele proprietário, ordenada pelo ID. |
| `snapshot()` | Emite `{schemaVersion = 1, horses = {...}}` em tabelas Luau serializáveis. Inclui todos os proprietários e destina-se a código servidor. |
| `new(dependencies, snapshot?)` | Inicializa uma coleção em memória. Quando recebe dados salvos, valida a versão e cada registro antes de retornar a coleção. Versões desconhecidas, registros inválidos e IDs repetidos geram erro. |

O registro contém um perfil com nome, raça, sexo de cadastro, nascimento, pelagem, marcações, dimensões, temperamento, atributos iniciais e IDs parentais opcionais. Ele guarda saúde, energia, experiência e confiança no estado. Timestamps são segundos Unix inteiros e o nascimento precisa ocorrer até a data de criação. Proprietários são IDs de usuário positivos no intervalo de inteiros seguros. Nome aceita UTF-8 válido com até 96 bytes. Os identificadores admitem letras ASCII, algarismos, hífen e sublinhado, com até 64 caracteres e início alfanumérico.

Os parâmetros iniciais de altura (30 a 300 cm), peso (10 a 2.000 kg), atributos e escalas de estado (0 a 100, com experiência inteira não negativa) servem à validação técnica do jogo. As faixas de dimensões valem para o cadastro em geral. A linhagem permite progenitores opcionais e rejeita o próprio cavalo e a repetição do mesmo ID. Modelagem de crescimento, confirmação de parentesco e catálogo completo de pelagens, marcações e temperamentos ficam nas etapas seguintes.

Criação e restauração copiam e congelam os registros e suas tabelas internas. O snapshot carrega valores em tabelas simples, sem metatables ou instâncias Roblox. A lista de registros do snapshot é independente e ordenada por ID. Mudanças incompatíveis precisam de migração explícita, inclusive se um ID de raça gravado deixar de ser reconhecido.

Serviços de gameplay podem carregar `HorseRegistryService` para compartilhar o mesmo registro no servidor. Em uma integração futura, a identidade do solicitante virá do `Player` conhecido pelo servidor. A camada de rede deve enviar apenas a projeção autorizada para aquele jogador. Recursos visuais serão associados pelo ID estável do cavalo.

## Inventário e equipamentos

`ItemCatalog` publica definições versionadas. `Inventory` concentra as operações de estoque, equipamento e restauração em Luau puro para que a alteração de slot e a devolução à bolsa ocorram juntas. `InventoryService` conecta os GUIDs do Roblox e consulta a propriedade e a raça pelo `HorseRegistryService`. Cada instância tem uma localização única, e slots equinos usam o ID lógico do cavalo. Consulte os [contratos de inventário e equipamentos](inventario-equipamentos.md) para a API, os limites, a versão do snapshot e os slots de integração visual.

## Saúde, alimentação e cuidados

`HorseCare` simula necessidades, condições e recuperação sob demanda em Luau puro. `HorseCareService` conecta o relógio, aleatoriedade, registro de cavalos e inventário. O `HorseRegistry` publica saúde, energia e confiança com substituição de registros imutáveis. O snapshot de cuidados guarda os demais campos, histórico e sequência. A confirmação rejeita vitais desatualizados antes de consumir estoque. Consulte os [contratos de saúde e cuidados](saude-e-cuidados.md) para parâmetros, ações e restauração.

## Genética, reprodução e crescimento

`Genetics` implementa Extension, Agouti e potenciais simulados em Luau puro. `Breeding` deriva o pedigree do registro, consulta saúde e condição corporal, valida coberturas e persiste uma previsão genética por gestação. `BreedingService` integra as dependências do servidor. O registro usa o ID de gestação como chave de idempotência para o parto. Idade e parentesco permanecem no registro. Dimensões e maturação são projeções calculadas. Consulte os [contratos de genética e reprodução](genetica-reproducao.md) para regras, parâmetros, referências e restauração.

## Treinamento e progressão

`HorseTraining` combina catálogo, sessões, autorizações, curva de XP, habilidades adquiridas e avaliações lógicas. A conclusão prepara ganhos, confirma o esforço pelo `HorseCare` e usa a revisão premiada no `HorseRegistry` para bloquear duplicação após restauração. `TrainingService` injeta crescimento, genética e equipamento. [Contratos e simulação](treinamento-progressao.md)

## Economia, mercado e comércio

`Economy` reúne carteiras, recibos, loja, anúncios e confirmação bilateral em Luau puro. `MarketRules` concentra preços e avaliação. `HorseMarket` prepara mudanças de propriedade e genética depois das validações. `EconomyService` liga inventário, registro, reprodução, cuidados e treinamento. O journal confirma saldos e revisões de estoque e propriedade ao restaurar. [Contratos, parâmetros e simulação](economia-comercio.md)

## Exploração, captura e domesticação

`RegionCatalog` define populações fictícias e limites. `WildEncounters` determina geração, comportamento, acesso e reserva em Luau puro. `CaptureAcquisition` confirma o registro pelo identificador da captura e completa genética e cuidados. `CaptureService` conecta o inventário e o domínio a um adaptador confiável de acesso, presença e capacidade. [Contratos e simulações](exploracao-domesticacao.md)

## Haras, fazendas e propriedades

`PropertyManagement` controla terreno, instalações, alocações e permissões. `PropertyCatalog` define custos, requisitos e pontos lógicos. `CapacityService` compartilha vagas e reservas entre registro, reprodução, captura e mercado. O registro contabiliza cavalos, o inventário controla o depósito e a economia confirma investimentos por recibo. `PropertyService` integra as operações no servidor e a restauração recompõe as reservas pelas intenções de captura e gestação. [Contratos, balanceamento e simulações](haras-propriedades.md)

## Competições, campeonatos e eventos

`Competitions` mantém agenda, inscrição, estado, julgamento congelado e temporadas em Luau puro. `CompetitionCatalog` contém categorias, critérios e avaliações determinísticas. O adaptador `CompetitionService` lê registro, inventário, genética, reprodução, saúde e treinamento pelo servidor. Economy guarda os recibos de SEL e HorseCare guarda o recibo de esforço por prova e cavalo. `CompetitionProjections` publica reputação e valorização como consultas para os serviços de haras e mercado. [Contratos, regulamentos consultados e simulação](competicoes-eventos.md)

## Interfaces, HUD e comunicação

`InterfaceModel` valida consultas e monta projeções paginadas. `InterfaceController` trata navegação, seleção, confirmações, concorrência de respostas e descarte. `InterfaceApp` usa componentes Roblox e `Theme`; o bootstrap usa o adaptador de comunicação do servidor. `InterfaceService` oferece leituras vinculadas ao `Player` autenticado. Projeções de exploração e competições têm dependências opcionais de sessão. [Design, telas e contratos](interfaces-experiencia.md)

## Persistência e integração

`ServiceContainer` reúne os serviços existentes. `WorldSnapshots` salva e restaura um agregado do mundo, e `WorldSession` usa revisões, lease com vencimento e fencing. O modo padrão usa memória; DataStore real está restrito ao ambiente de teste no Studio. O gateway valida remotes e autoriza apenas operações pessoais cobertas pelo piloto. [Arquitetura de gravação, ameaças e recuperação](persistencia-seguranca.md)

## Apresentação 3D e montaria

`src/shared/visual` concentra contratos Luau puros para manifestos, rig semântico, análise de contato dos cascos, catálogo de animações, andamento e aparência. A projeção vincula dados autorizados pelo `horseId` e mantém separadas a fase de crescimento e a disponibilidade de um modelo. A seleção futura exige versão do ativo e rig aprovados. O `Workspace` e os assets importados ainda aguardam integração espacial.

`src/server/mount` contém `MountState`, que gerencia reservas, confirmações e recuperação por cavalo e cavaleiro, e `VisualService`, que integra o domínio à aba Aparência. A limpeza de sessão, saída e remoção de personagem passam pelo bootstrap. Confirmação física, posicionamento, morte e remoção da entidade devem ser atestados por um adaptador da engine antes de expor montaria. O gateway vigente mantém seus comandos existentes. A projeção visual reutiliza o agregado durável sem alterar o esquema de persistência. [Contratos de assets, rig, animação e montaria](contratos-3d.md) · [Pipeline e critérios de aprovação](pipeline-3d.md)

## Critérios antes de expandir

Validar a montagem por dois clientes, a recusa de interação fora de alcance, a desmontagem segura, o respawn e a limpeza após desconexão. Conferir animação em observador remoto e simular latência. Adicionar outros serviços quando a fatia demandar contratos revisáveis e evidência no Studio.
