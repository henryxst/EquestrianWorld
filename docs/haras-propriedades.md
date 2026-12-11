# Haras, fazendas e propriedades

A propriedade é o centro de manejo, armazenagem, reprodução e treinamento. A configuração provisória concede ao jogador uma propriedade principal com ID estável `haras_<userId>`, região do catálogo de exploração, nome personalizável e data de aquisição. O vínculo entre proprietário e terreno é explícito para permitir uma migração futura para múltiplos terrenos. As especializações disponíveis são pequeno sítio, fazenda, haras, centro de treinamento, centro de reprodução e centro equestre. A especialização pode mudar e não restringe construções.

O primeiro terreno custa 0 SEL na configuração padrão. Tem 24 unidades lógicas, 16 ocupadas pela sede, baia, piquete, depósito, bebedouro e comedouro. Oferece quatro vagas de plantel, oito posições de estoque e quatro unidades iniciais de pastagem no piquete. Alimento e água armazenáveis vêm do inventário do jogador. O serviço servidor deve conceder a propriedade após inicializar o perfil do jogador ou restaurá-la se já existir. A concessão rejeita repetição e pode cobrar um valor inicial configurável pela carteira existente.

## Catálogo e balanceamento

Os custos e capacidades abaixo valem para o nível 1. Vagas de alocação e vagas de plantel têm funções distintas. Um redondel permite alojar temporariamente um cavalo para exercer treino sem aumentar o limite do plantel.

| Instalação | SEL | Área lógica | Alocação | Plantel | Estoque | Requisito |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Baia | 240 | 4 | 2 | 2 | 0 | — |
| Piquete | 160 | 5 | 2 | 2 | 0 | — |
| Pastagem | 220 | 6 | 2 | 2 | 0 | — |
| Redondel | 210 | 4 | 1 | 0 | 0 | — |
| Pista de treinamento | 320 | 6 | 1 | 0 | 0 | Redondel |
| Pista de marcha | 340 | 6 | 1 | 0 | 0 | Redondel |
| Maternidade | 300 | 5 | 1 | 1 | 0 | Baia |
| Selaria | 145 | 2 | 0 | 0 | 3 | — |
| Depósito | 180 | 3 | 0 | 0 | 8 | — |
| Bebedouro | 85 | 1 | 0 | 0 | 0 | — |
| Comedouro | 85 | 1 | 0 | 0 | 0 | — |
| Área veterinária | 300 | 4 | 1 | 0 | 0 | Baia |
| Centro de reprodução | 430 | 5 | 2 | 0 | 0 | Maternidade |
| Casa sede | 200 | 2 | 0 | 0 | 0 | — |
| Cerca | 55 | 1 | 0 | 0 | 0 | — |
| Portão | 65 | 1 | 0 | 0 | 0 | Cerca |

Expandir aumenta a área em 12 por nível até o nível 5. Cada expansão custa 420 SEL multiplicados pelo nível atual. Instalações podem chegar ao nível 3. Cada melhoria ocupa uma unidade de área e custa o preço base multiplicado pelo nível anterior. As vagas e o estoque de cada instalação são multiplicados pelo nível. O conforto de instalações que recebem cavalos aumenta em 5 pontos por nível, limitado a 100. Os tetos técnicos são 200 vagas de plantel e 200 posições de estoque por propriedade.

A manutenção pode ser paga a cada sete dias e custa 8 SEL por instalação. Atraso reduz os indicadores de conservação e higiene, sem gerar dívida nem bloquear as operações essenciais. O painel mostra preço e disponibilidade física das obras e melhorias. O saldo definitivo é validado na confirmação. Obra, expansão e manutenção são imediatas no piloto. Para construção temporizada, uma revisão futura poderá usar o recibo de obra como identidade de ordem com prazos e estado de conclusão persistidos, publicando o benefício apenas ao concluir.

## Alocação, plantel e admissões

`HorseRegistry` é a fonte de identidade, proprietário, linhagem e número de animais. `CapacityService` usa o limite definido pela propriedade e as reservas de `PlantelCapacity`. Sem uma propriedade concedida, vale o limite legado de oito vagas. A disponibilidade é o maior valor entre zero e limite menos ocupação menos reservas. O excedente mede cavalos efetivamente acima do limite. Um cavalo sem alocação continua ocupando a vaga do plantel.

| Operação | Fluxo |
| --- | --- |
| Compra | O mercado verifica vaga antes de concluir a transação. A confirmação síncrona do registro reserva e ocupa a vaga pelo mesmo recibo. Se faltar capacidade, a carteira e a oferta permanecem disponíveis para uma nova tentativa. |
| Captura | O encontro reserva a vaga ao persistir a intenção de aquisição. O registro consome a reserva na confirmação. Cancelamento ou expiração a libera quando o animal ainda não foi registrado. Uma captura já registrada pode reconciliar os cuidados e a genética mesmo sem vaga livre. |
| Reprodução | `Breeding` verifica a capacidade e reserva pelo ID da gestação após validar uma concepção bem-sucedida. O parto fica garantido mesmo acima do limite e converte a reserva em ocupação. Um potro nasce sem alocação e pode ser encaminhado depois para uma instalação com vaga. |
| Transferência | Cada alocação vincula cavalo, instalação e marcador da posse. Venda invalida o vínculo, inclusive se o vendedor recomprar o mesmo cavalo antes de abrir seu painel. O novo proprietário escolhe a alocação. |

Cada cavalo só pode ocupar uma instalação, com reatribuição e remoção explícitas. Baias, piquetes, pastagens, maternidades, áreas veterinárias e de treino têm lotação própria. No excedente, o plantel permanece intacto e a propriedade pode ampliar capacidade ou transferir cavalos pelas regras existentes.

## Manejo e painel

- **Estoque e cuidados.** `Inventory` move pilhas e itens individuais entre bolsa e armazém mantendo ID e durabilidade. Cada posição comporta uma pilha ou uma instância. O destino deve comportar o item, e equipamentos vestidos precisam ser removidos antes da transferência. A mesma chave com os mesmos parâmetros não repete o movimento.
- **Alimento e água.** Comedouro permite servir feno, ração e aveia quando aceitos pelo `HorseCare`. O bebedouro usa `porcao_agua` do depósito. A ação consome o estoque apenas ao confirmar os vitais e mantém as validações de necessidade, porção, intervalo e sequência.
- **Piquetes e pastagens.** A projeção usa relógio injetável. A cada 300 segundos completa um ponto até quatro vezes o nível da instalação. Pastejo retira porções desse saldo e aplica as mesmas regras de alimentação do cuidado. Descanso usa o ambiente de abrigo ou pastagem do local. Higiene, conservação e conforto do local são indicadores administrativos. Necessidades do animal permanecem em `HorseCare`.
- **Treino e recuperação.** Redondel recebe trabalho de chão e modalidades compatíveis. A pista de marcha aceita marcha picada, batida e transições. A pista de treinamento acomoda as demais atividades aceitas pelo sistema de treinamento. Sessões, esforço, fadiga, maturidade, recuperação e XP continuam em `HorseTraining` e `HorseCare`. A área veterinária direciona descanso, higiene e tratamento simulado ao serviço de cuidados. Sua alocação pode separar o animal enquanto se recupera.
- **Reprodução.** A égua deve ocupar maternidade ou centro de reprodução. O garanhão deve estar alojado em baia, área de manejo ou centro de reprodução compatível. Genética, ciclo e pedigree permanecem em `Breeding`, `Genetics` e `HorseRegistry`.
- **Administração.** `dashboard` apresenta plantel e reservas, instalações, inventário agregado, gestações, potros, sessões ativas, cavalos que precisam de cuidados, saldo, receitas, despesas, patrimônio estimado e melhorias. As receitas e despesas vêm do histórico recente da carteira. O patrimônio soma saldo, avaliação dos animais e investimento registrado em aquisição, obra e expansão, sem cotação de estoque.
- **Papéis.** Visitantes e pessoas marcadas como colaborador ou administrador podem consultar apenas a ficha pública e o próprio papel. Operação, estoque, saldo, cavalos e painel completo exigem o proprietário. Para funcionários futuros, o contrato de design deve vincular cada tarefa autorizada ao terreno, à função (tratador, treinador, veterinário, administrador ou funcionário rural), ao objeto, ao prazo e à chave de execução idempotente. O piloto não executa tarefas automáticas nem cria vínculos de contratação.

## Contrato visual e integração servidor

O painel publica `plotId`, ordem, deslocamento lógico no terreno, área, orientação de 0 a 3 e pontos semânticos como entrada, saída, nascimento, alimentação, descanso, treino e limite. A soma de áreas respeita a capacidade lógica do lote. O adaptador de mapa poderá converter esses campos em terreno, volumes, posições, entradas, saídas, limites e pontos de interação. Os valores atuais são independentes de coordenadas definitivas e de IDs de assets.

`PropertyCatalog` define benefícios e requisitos. `PropertyManagement` valida e publica operações com dependências injetadas. `PropertyService` liga os serviços Roblox. As chamadas de servidor recebem a identidade de um contexto confiável. Um adaptador de rede futuro deverá derivar o jogador do `Player` autenticado e publicar apenas a projeção autorizada.

## Persistência e recuperação

A propriedade usa snapshot v1 com identidade, região, tipo, histórico e recibos de obras, permissões, pastagem, alocações e espelho das reservas. O armazenamento e os recibos de movimento são campos opcionais no snapshot v1 de `Inventory`. A restauração rejeita IDs de itens repetidos entre bolsa e depósito. O journal de `Economy` conserva débitos de aquisição, construção e manutenção por chave e referência.

As operações pagas validam a alteração em memória antes do débito. Se a resposta do pagamento falhar após registrar o débito, o recibo exato permite publicar a melhoria. Uma falha anterior ao débito deixa estrutura e saldo intactos. Repetir uma chave com a mesma operação retorna o registro anterior. O bloqueio em memória impede reentrada na confirmação.

Restaure o registro, inventário, cuidados, reprodução, treinamento, economia e encontros antes da propriedade. Reprodução e encontros recompõem reservas pendentes pelas próprias intenções. A propriedade valida seu espelho sem ressuscitar reservas canceladas e concilia reservas já atendidas. Reexecuta o histórico para validar área, requisitos, custo e recibos. Descarta associações cuja posse mudou. Divergência de journal, ocupação inválida de uma instalação ou estoque acima do limite interrompe a restauração. A publicação em memória foi exercitada com falhas simuladas. Gravação coordenada entre serviços, DataStore, integração de rede e execução no Roblox Studio ficam para validação posterior.

## Simulações determinísticas

Todos os perfis de teste começaram com 2.000 SEL, dois cavalos e a configuração provisória. As duas execuções produziram a mesma tabela. O cenário de despesas excessivas preservou a propriedade e retomou a manutenção após uma receita rural.

| Perfil | Área usada/total | Plantel/limite | Reservas | Slots de estoque usados/total | Despesas (SEL) | Saldo (SEL) | Resultado |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Iniciante | 16/24 | 2/4 | 0 | 1/8 | 0 | 2000 | 1 porção servida |
| Pequeno criador | 21/24 | 2/5 | 1 | 0/8 | 300 | 1700 | 1 gestação reservada |
| Haras reprodutivo | 26/36 | 3/5 | 0 | 0/8 | 1150 | 850 | 1 potro registrado |
| Centro de treinamento | 26/36 | 2/4 | 0 | 0/8 | 970 | 1030 | 1 sessão de marcha |
| Propriedade em expansão | 23/48 | 2/6 | 0 | 0/16 | 1660 | 340 | nível 3 com 16 slots de estoque |
| Despesas excessivas | 26/48 | 2/5 | 0 | 0/8 | 2054 | 46 | 1 expansão recusada, manutenção paga após receita de 100 |
