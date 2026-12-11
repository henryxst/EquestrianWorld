# Contratos de saúde, alimentação e cuidados

Os parâmetros são regras provisórias de gameplay. A condição equina é representada por estados simulados, com sintomas descritivos, progressão e requisitos de recuperação do jogo. O piloto usa um piso de 1 para o dano à saúde, sem morte permanente. Essa decisão fica para revisão da direção do projeto.

## Fontes de estado

| Fonte | Dados oficiais |
| --- | --- |
| `HorseRegistry` | Saúde, energia, confiança e experiência. A etapa de cuidados atualiza os três primeiros. O perfil e a experiência permanecem com o registro. |
| `HorseCare` | Saciedade, hidratação, higiene, condicionamento, estresse, fadiga, cascos, condição corporal, descanso, condições ativas, relógio, sequência e histórico. |
| `Inventory` | Estoque de consumíveis e instâncias de ferramentas. |

O adaptador `HorseCareService` injeta o relógio, o gerador aleatório e os serviços existentes. A lógica pura exige o proprietário atual do cavalo em todas as operações. A apresentação futura deve receber projeções autorizadas. O servidor escolhe ambiente, permissão de acesso à água e eventos de exposição a partir do contexto de jogo.

## Interface do servidor

| Operação | Contrato |
| --- | --- |
| `create(owner, horseId)` | Inicializa as necessidades de um cavalo cadastrado que ainda esteja sem estado de cuidados. |
| `get(owner, horseId)` | Retorna uma cópia de avaliação com necessidades, vitais, condições, aptidão para esforço e multiplicador de movimento. |
| `advance(owner, horseId, environment?)` | Processa o tempo decorrido sob demanda. Atualizações no mesmo instante preservam o resultado. |
| `act(owner, horseId, request, environment?)` | Valida e executa uma ação. Usa ambiente confiável e aplica tempo pendente antes da ação. A sequência inteira começa em 1 e aumenta apenas após sucesso. |
| `snapshot(owner, horseId)`, `restore(owner, horseId, value)` | Exportam e restauram o estado versionado. A restauração exige um cavalo carregado e ainda sem estado de cuidados. |
| `describeCondition(id)` | Retorna a descrição simulada e a chave de cuidado do catálogo de condições. |

## Tempo e parâmetros

- O padrão usa passos de 60 segundos, teto de 3.600 segundos por ausência e histórico das últimas 16 ações. O tempo parcial é acumulado. Apenas passos completos aplicam alterações, com o ambiente e o modo de descanso vigentes na avaliação.
- O relógio retorna segundos Unix inteiros, finitos e seguros. Uma regressão é rejeitada com o estado anterior intacto. Se o intervalo exceder o teto offline, o excesso é descartado, a simulação usa taxas de abrigo e suprime dano à saúde nesse avanço. Necessidades e condições ainda evoluem dentro do teto.
- As necessidades começam na escala padrão de 0 a 100. Saciedade, hidratação, higiene e cascos começam cheios. Condicionamento e condição corporal começam em 40 e 70. Fadiga e estresse começam em 0. A configuração permite alterar escala, passo, teto offline e tamanho do histórico.
- Por passo, saciedade perde 1 ponto. Hidratação perde 1 em abrigo ou pasto e 3 no calor. Higiene perde 1 em abrigo e 2 fora dele. Cascos perdem 1 fora de abrigo. Descanso recupera energia, reduz fadiga e estresse e restaura condição corporal quando há saciedade suficiente.
- O esforço usa a energia oficial do registro. Caminhada, marcha, trote e galope custam 4, 8, 11 e 17 de energia por ação. Também afetam fadiga, hidratação, higiene, cascos, estresse e condicionamento. O esforço é bloqueado se saúde estiver em 20 ou menos, hidratação abaixo de 20% da escala, fadiga a partir de 85%, gravidade de condição a partir de 80 ou energia insuficiente. O contrato de esforço pode ser ligado futuramente a montaria, treino e competições.
- A avaliação fornece um multiplicador de movimento entre 0,25 e 1 conforme fadiga e a pior condição. Velocidade, resistência, agilidade, qualidade do andamento e outras consequências poderão consumir essa avaliação nas etapas próprias.

## Ações, estoque e recuperação

Cada tipo tem intervalo mínimo em segundos. Alimentação usa 120, água, descanso e atividade usam 60, higiene usa 90, tratamento usa 180 e exposição usa 120.

| Ação | Dados e efeito |
| --- | --- |
| `feed` | `itemId` e `amount`. Feno, capim, ração, aveia, cenoura, maçã e suplemento têm valores de jogo de saciedade e energia e limites de 1 a 3 porções por ação. Suplemento exige condicionamento a partir de 45% da escala. O estoque é consumido após validação. |
| `water` | `source` recebe `trough`, `river` ou `container`. Recuperam 25, 20 ou 15 pontos. O recipiente consome uma porção de água do estoque. Bebedouro e rio dependem de validação espacial futura no servidor. |
| `rest` | Inicia descanso. Atividade encerra o modo de descanso. |
| `activity` | `activity` recebe `walk`, `marcha`, `trot` ou `gallop`. Registra esforço lógico sem comandar o movimento. |
| `groom` | `method` recebe `brush`, `hoof_cleaning`, `bath` ou `wipe`. A escovação usa `instanceId` de uma escova disponível com durabilidade positiva. O limpador de casco também é reutilizável. Banho consome água e limpeza leve consome pano. A higiene aumenta confiança em 1 ponto por ação. |
| `treat` | `conditionId` identifica uma condição ativa compatível com o kit de cuidados de jogo. Consome uma unidade e inicia recuperação. |
| `exposure` | `conditionId` identifica carrapatos, verminoses ou ferimentos leves. O servidor registra um evento de risco e usa o gerador aleatório injetado. Em abrigo, a chance do piloto cai a um quarto da chance externa. |

Desidratação surge abaixo de 20% de hidratação e melhora a partir de 40%. Fadiga excessiva surge a partir de 80% de fadiga e melhora em repouso até o limite de 35%. Problemas de casco surgem abaixo de 25% de condição dos cascos e melhoram a partir de 55%. Carrapatos, verminoses e ferimentos leves progridem até iniciar recuperação pelo kit e descanso. Condições ativas guardam gravidade, momento de início e indicador de recuperação. Acúmulos de gravidade reduzem desempenho e podem reduzir saúde. Uma avaliação é informação de jogo e protocolos veterinários reais ficam fora desse modelo.

## Integridade e persistência

A operação prepara uma cópia de necessidades e vitais, valida a propriedade, a sequência, o intervalo e os demais requisitos, e só então solicita a confirmação do registro. `HorseRegistry.commitCareVitals` confirma a revisão exata da tabela de vitais, valida a nova versão imutável e executa o consumo síncrono antes de publicar. `Inventory.remove` verifica toda a quantidade antes de alterar o estoque. Se qualquer validação ou o consumo falhar, vitais, necessidades e sequência seguem na versão anterior. As dependências de confirmação e consumo são síncronas e operam em memória no servidor.

O snapshot de cuidados versão 1 contém identidade, necessidades, condições, modo de descanso, último instante, segundos pendentes, sequência, histórico e horários de cooldown. O snapshot anterior do registro de cavalos continua guardando os vitais. Restaure primeiro o registro de cavalos e então os cuidados. Um cavalo com apenas o snapshot anterior pode iniciar os novos campos com `create`. Os novos itens estendem o catálogo de inventário sem mudar IDs anteriores ou sua versão de leitura. Uma futura persistência precisa coordenar os snapshots de cavalo, cuidados e estoque na mesma revisão de salvamento.

A validação Luau confirmou que consumo rejeitado permite tentar novamente com a mesma sequência e que cooldowns sobreviveram à restauração mesmo após um evento sair do histórico. A validação de DataStore, remotes, fontes de água e adaptadores no runtime Roblox segue pendente.
