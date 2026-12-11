# Contratos 3D, animação e montaria

A Aurora é a referência de produção para uma égua adulta Mangalarga Marchador de marcha picada. O manifesto `aurora` está pendente. Arquivos, autoria, licença, pelagem individual, medidas, duração dos clipes e IDs do Studio serão preenchidos quando houver evidência. [Guia da Aurora](aurora.md)

## Asset e identidade

`AssetContract` define versão de esquema, ID e versão do ativo, tipo, estado, arquivo e licença com origem e prova dos direitos. Para cavalos, inclui raça, sexo, fase etária, rig compatível, clipes e attachments. Registra dimensões medidas, unidade, escala, frente e cima, pivô, vértices, triângulos, materiais, texturas e LODs. O produtor informa o orçamento estimado e anexa as medições ao passar os portões de qualidade. `pending` representa uma lacuna de produção, `fixture` identifica um ensaio sintético, `review` indica revisão e `approved` exige evidências individuais. O servidor selecionará versões aprovadas pelo ID lógico do cavalo e pela combinação de raça, sexo e fase, quando houver catálogo de produção. Nome de exibição pode mudar e nunca identifica um modelo.

Os modelos de mundo têm templates para terreno, haras, baia, piquete, pastagem, cerca, portão, redondel, pista, centro de competição, vegetação, rocha, estrada, trilha, lago e rio. Cada template especifica pontos de interação e política inicial de colisão e streaming. Unidades, orientação, pivô, dimensões, direito de uso, triângulos, materiais e texturas entram no manifesto durante a revisão. Use terreno nativo onde fizer sentido, proxies simples em estruturas e colisão desativada em folhagem decorativa. Porteiras usam um conjunto atômico pequeno com interação autoritativa. Uma instância carregada pelo cliente serve à apresentação e nunca comprova proximidade.

## Rig semântico

A versão do rig enumera 46 papéis. Mandíbula, orelhas, ponta da cauda, segundo segmento de pescoço e quartelas podem ficar sem osso próprio quando o rig de origem preserva os apoios, as cadeias essenciais e os 23 attachments. Quando faltar um detalhe opcional, a hierarquia mapeia para o ancestral semântico disponível. O portão visual continua exigindo deformação adequada. O mapa referencia nomes de origem e valida hierarquia, ciclos, duplicatas, papel de deformação e lado do membro. Ossos auxiliares podem permanecer no arquivo editável. Documente como eles se relacionam com os deformadores e confira a hierarquia final depois do bake. No fixture os nomes semânticos coincidem com os nomes exportados. Em um rig adquirido, os nomes existentes podem ser mapeados na cópia de trabalho.

| Região | Requisitos de inspeção |
| --- | --- |
| Eixo e silhueta | Raiz ao nível do solo na pose de referência. Pelve, lombo, coluna torácica e pescoço sustentam cernelha, dorso, garupa, peito e abdômen. Articular cabeça, mandíbula, orelhas e segmentos de cauda. Conferir vistas lateral, frontal e traseira. |
| Anterior esquerdo e direito | Escápula → úmero/ombro → rádio/cotovelo → carpo → metacarpo → boleto → quartela → casco. Verificar liberdade da escápula e aprumo no apoio. |
| Posterior esquerdo e direito | Pelve → quadril → fêmur → joelho posterior → tíbia → jarrete → metatarso → boleto → quartela → casco. Verificar flexão do joelho posterior e do jarrete sem inversão, especialmente na passagem pelo abdômen. |
| Attachments | 23 pontos semânticos em ossos definidos, incluindo quatro cascos, aproximação e saída de ambos os lados, assento, postura, sela, manta, cabeçada, cabresto, rédeas, estribos, proteção dos quatro membros e acessórios. Validar posição e orientação em pose neutra, marcha e transições. |

## Catálogo e movimento

`AnimationCatalog` lista 20 registros pendentes. Locomoção e transição incluem `Idle`, `Walk`, `Trot`, `MarchaPicada`, `MarchaBatida`, `Canter`, `Gallop`, `Stop`, `Backward`, `TurnLeft`, `TurnRight` e `Jump`. Ações incluem `Rear`, `Graze`, `Drink`, `LieDown`, `StandUp`, `Mount`, `Dismount` e `FearReaction`. Cada clipe registra versão, rig, ciclo, prioridade e política de movimento. Na aprovação, preencher duração, velocidade de referência quando aplicável, contatos e marcadores sincronizados, e ID no Roblox quando publicado. `rider_seated` e `rider_clear` são convenções de sincronização. A confirmação sempre depende do adaptador físico do servidor.

`GaitState` é logicamente independente do Studio. Valida transições, solo, inclinação, aptidão, equipamento, fase atual e faixas de velocidade. O caminho entre as duas marchas passa pelo passo. Entrada em montaria e retorno a repouso exigem quase imobilidade. Aceleração, frenagem e duração de mistura são parâmetros do adaptador e precisam de validação. A fase normalizada passa entre ciclos de locomoção. A produção deve alinhar ainda a fase de contato do casco de referência antes de misturar clipes. A taxa do clipe segue velocidade medida dividida pela referência com limite de ajuste. O servidor aplica o deslocamento. Clipes cíclicos são produzidos no lugar, preservando a oscilação corporal, e a ação de salto exigirá fechamento entre trajetória física e animação. Calibrar orientação pela tangente, raio de curva, altura e normal do solo com observação no servidor. Testar derrapagem, passadas fora de fase e dupla aplicação de deslocamento na engine.

## Modelo e cavaleiro no Roblox

Montar um `Model` ligado ao `horseId` do `HorseRegistry`, com parte raiz configurada como `PrimaryPart`, colisores simplificados e `MeshPart` com skin para a apresentação. Usar `Bone` para deformação e `AnimationController` com `Animator` para o quadrúpede. A proposta usa controlador de movimento próprio para o cavalo. O `Humanoid` continua útil no avatar do cavaleiro. Criar os pontos críticos no Studio a partir do mapa semântico e conferir os transforms. Identificadores de asset/rig e estado exibido podem ser espelhados como atributos; as regras continuam nos serviços do servidor. O FBX circular testado em Blender preservou os marcadores de referência. O comportamento desses marcadores no importador Roblox precisa de validação por versão.

Começar a integração com avatar R15. Ensaiar escala de avatar, quadril na sela, inclinação do tronco, mãos nas rédeas, pés nos estribos e postura com o ciclo do cavalo. Conferir câmera, entrada e saída, roupa e interseções. Só admitir outro rig de avatar após validar sua postura. Enquanto o avatar estiver sob controle de montaria, o adaptador terá de recuperar entrada, câmera, vínculos e colisão após interrupções.

## Autoridade e recuperação

`MountState` reserva cavalo e cavaleiro de forma exclusiva. Consulta existência, autorização, maturidade, saúde, energia, confiança, sela, modelo e proximidade observada. O token da reserva é conferido pelo servidor na confirmação junto com o atestado de vínculo físico. Na desmontagem, o adaptador confirma posição segura e desvinculação. A implementação futura deve verificar espaço livre, piso alcançável e livre de riscos nos lados de saída, distância coerente e posição final do avatar. Falha de limpeza preserva a exclusividade em recuperação até nova tentativa. Expiração, morte, troca de personagem, remoção de cavalo, desconexão e desligamento têm contrato de invalidação. O bootstrap conecta remoção de personagem, saída e encerramento. O adaptador físico futuro deve acionar morte e remoção da representação equina no momento do evento.

O adaptador nativo atual mantém a montaria física indisponível. Antes de habilitá-la, validar controle de rede, colisão, inclinação, obstrução na desmontagem e dois jogadores disputando o mesmo cavalo. O cliente poderá expressar intenção por um comando limitado quando houver um gateway aprovado. A confirmação do vínculo, posição, eventos e velocidade verificados pertencem ao servidor.

## Integrações e apresentação

| Origem | Dados consumidos |
| --- | --- |
| HorseRegistry e Genetics | Identidade autorizada, raça, sexo, pelagem fenotípica e marcações. Resolução de material para alazão, preto e castanho conforme catálogo existente. Crina, cauda e casco têm chaves de material, com variante de casco pendente. |
| Breeding | Recém-nascido, potro, jovem, adulto e idoso recebem chaves distintas de forma. A produção precisa modelar proporções, distribuição de massa e postura por fase. O modelo adulto fica indisponível para potros. |
| HorseCare | Saúde, energia, capacidade de trabalho e confiança da fonte original. |
| Inventory | Sela e estribos, manta, cabeçada e rédeas, cabresto, proteção e acessórios seguem os slots autorizados e o mapa de pontos. Cada instância equipada entra uma vez na projeção. |
| WildEncounters | O conversor puro recebe medo e comportamento e sugere repouso ou reação. A conexão com entidades selvagens, navegação e streaming entra com o futuro adaptador espacial. |
| PropertyManagement, Training e Competitions | A projeção lê alojamento ou pastagem, treino e inscrição ativa scoped ao dono e ao cavalo. Sugere repouso, pastar, beber ou andar conforme contexto. |
| Interfaces | Aba Aparência apresenta a projeção autorizada e a disponibilidade do modelo. |
| Persistência e RemoteGateway | Identidade, estado e permissões continuam no agregado existente. Reservas de montaria duram a sessão. O gateway permanece sem comandos públicos de montaria e movimentação. |
