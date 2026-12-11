# Treinamento, experiência e progressão

## Fontes de estado

| Fonte | Dados oficiais |
| --- | --- |
| `HorseRegistry` | Propriedade, XP, revisão da última recompensa, saúde, energia e confiança. Os atributos iniciais de velocidade, resistência e agilidade continuam no perfil. |
| `HorseCare` | Necessidades, condição corporal e dos cascos, condicionamento, estresse, fadiga, condições ativas e descanso. |
| `Breeding` e `Genetics` | Estágio, maturação, elegibilidade para montaria e potenciais herdáveis. Cavalos sem genótipo cadastrado usam potencial neutro de 50 na projeção. |
| `HorseTraining` | Sessões, histórico, aquisição de habilidades, prática por modalidade, contagens diárias e recuperação mínima entre sessões. Nível e notas são derivados. |

Atributo efetivo combina o atributo inicial com pontos adquiridos e incorpora a condição temporária. Condicionamento e confiança continuam vindo dos serviços existentes. Habilidades novas incluem força, equilíbrio, coordenação, obediência, flexibilidade, controle de andamento e transições. O treinamento usa predisposição para ganhos e notas, enquanto o genótipo permanece no cadastro de reprodução.

## Sessões

| Operação de servidor | Contrato |
| --- | --- |
| `start(owner, horseId, activity, intensity, sequence, setting?)` | O servidor usa o relógio injetado, valida identidade, idade, saúde e carga e reserva uma sessão por cavalo. A sequência começa em 1 e aumenta por sessão aberta. O ambiente opcional é definido por código servidor. |
| `finish(owner, horseId, sessionId, setting?)` | Revalida propriedade, prazo, equipamento, cotas e condição atual. Publica o resultado uma vez. A duração, o esforço e as recompensas são calculados no servidor. |
| `cancel(owner, horseId, sessionId)` | Encerra a sessão sem esforço nem recompensa. Pode ser usado após a janela de conclusão. |
| `projection(owner, horseId, setting?)` | Retorna nível, marcos, pontos adquiridos, desempenho efetivo, confiança, condicionamento, notas lógicas e histórico limitado. |
| `snapshot(owner, horseId)`, `restore(owner, horseId, value)` | Exportam estado versionado, incluindo sessão ativa, cotas, habilidades, prática por modalidade e prazos. A cópia de XP serve para conferir a revisão do registro. |

O recém-nascido tem familiarização de baixa intensidade em `doma_racional`. O potro pode caminhar e iniciar trabalho de chão de baixa intensidade. Jovens podem fazer trabalho no chão até intensidade 2. Exercícios montados exigem fase adulta, maturação de pelo menos 90% e elegibilidade para montaria em `Breeding`. Idosos podem fazer atividades leves no chão. Esses limites representam o jogo.

Os participantes precisam atingir saúde de 55 ou 75 conforme a intensidade, hidratação de 35, saciedade de 30, condição corporal de 45 e condição dos cascos de 35 ou 55. Estresse e gravidade máxima das condições têm tetos mais rígidos nas cargas altas. A energia remanescente deve ser de pelo menos 12, e a fadiga projetada deve ficar em 75 ou menos. Estresse sobe com esforço intenso, e o condicionamento cresce com esforço e repetição controlada. Interações positivas de baixa intensidade elevam confiança com limite por repetição. Esperar o prazo mínimo libera nova tentativa. Recuperar energia e dissipar fadiga dependem do descanso em `HorseCare`.

As selas de trilha e Marchador podem poupar 1 e 2 pontos de energia em atividades montadas. O equipamento compatível precisa estar disponível no início e no fim para manter a economia. O ajuste se limita ao esforço da sessão.

## Atividades

Valores base para intensidade 1. As atividades montadas abaixo usam a projeção de maturidade e o ambiente, sem movimentação física.

| Atividade | Duração base (s) | XP base | Energia | Fadiga |
| --- | ---: | ---: | ---: | ---: |
| Doma racional e familiarização | 60 | 24 | 0 | 0 |
| Trabalho de chão | 120 | 38 | 4 | 4 |
| Caminhada | 120 | 36 | 4 | 4 |
| Trabalho em círculo | 160 | 46 | 6 | 7 |
| Resistência | 240 | 65 | 10 | 11 |
| Velocidade | 180 | 61 | 12 | 14 |
| Agilidade | 160 | 54 | 8 | 9 |
| Obediência | 120 | 39 | 3 | 3 |
| Equilíbrio | 150 | 45 | 5 | 6 |
| Transições | 180 | 55 | 8 | 8 |
| Marcha picada | 200 | 60 | 8 | 9 |
| Marcha batida | 200 | 60 | 9 | 10 |
| Trote | 150 | 50 | 8 | 9 |
| Galope | 180 | 58 | 12 | 14 |
| Saltos | 200 | 62 | 11 | 13 |
| Adestramento | 200 | 57 | 8 | 9 |

As notas avaliam passo, trote, galope, transições, marcha picada e marcha batida. As duas marchas são habilitadas para o Mangalarga Marchador no piloto. Potencial, prática específica, equilíbrio, coordenação, regularidade, cadência, resistência e condicionamento participam da avaliação. É uma nota lógica de jogo. A validação biomecânica depende de modelos, animações, apoio dos cascos e cadência no runtime. Há prática e notas para marcha picada, marcha batida, enduro, adestramento, salto, três tambores, provas funcionais e exposições.

## Balanceamento provisório

| Parâmetro | Padrão |
| --- | --- |
| XP cumulativo para alcançar nível `n` | `60 × (n − 1)²`. Níveis 2, 5, 10 e 20 exigem 60, 960, 4.860 e 21.660 XP. |
| Nível máximo, marcos e teto de XP | Nível 20 e marcos nos níveis 5, 10, 15 e 20. XP adicional para no teto de 21.660. Experiência de snapshots anteriores é preservada. |
| XP da sessão | XP base × `(0,8 + 0,2 × intensidade)` × retorno, arredondado para baixo e limitado pelo saldo até o teto. |
| Habilidade adquirida | Ganho arredondado de `(2 + intensidade) × (0,50 + potencial/125) × retorno`. Teto por habilidade de `floor(cap × (0,45 + potencial × 0,0055))`, com `cap = 100`. |
| Repetição por dia UTC | Até 8 conclusões por cavalo, no máximo 4 por atividade. Retornos de 100%, 65%, 35% e 20% em ordem. |
| Duração e esforço | Duração base × `(0,75 + 0,25 × intensidade)`. Energia e fadiga base multiplicadas pela intensidade de 1 a 3. |
| Recuperação e conclusão | `60 + 8 × fadiga aplicada` segundos antes da próxima sessão. Conclusão até 600 segundos após o prazo da sessão. |
| Histórico e prática | 16 resultados recentes por cavalo. Prática de modalidade limitada a 100. |

Curva de XP, nível máximo, teto de habilidade, limites diários, multiplicadores de duração e recuperação, histórico e tolerância de conclusão são configuráveis. Tabelas de atividade e especialização são parâmetros versionados no módulo.

## Simulação reproduzível

Execute `luau scripts/simulate-training.luau` na raiz. A simulação avança o relógio em sete dias, usa os mesmos módulos de produção e mede resultados em Luau CLI. Os perfis regular e de potencial alto seguem a mesma agenda. O perfil excessivo tenta seis treinos de velocidade na intensidade 3 por dia, sem descanso entre eles. O perfil de cuidados insuficientes não recebe alimentação, água ou descanso adicional.

| Perfil | Concluídas | Bloqueadas | XP | Nível | Obediência | Resistência | Cond. | Nota MP | Esp. MP | Energia | Água |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Iniciante | 7 | 0 | 266 | 3 | 21 | 30 | 47 | 20 | 0 | 100 | 97 |
| Potencial alto | 28 | 0 | 1288 | 5 | 28 | 86 | 68 | 42 | 5 | 100 | 97 |
| Regular | 28 | 0 | 1288 | 5 | 21 | 72 | 68 | 30 | 3 | 100 | 97 |
| Excessivo | 7 | 35 | 595 | 4 | 0 | 30 | 61 | 11 | 0 | 64 | 57 |
| Especialista em marcha | 28 | 0 | 1393 | 5 | 0 | 30 | 68 | 40 | 44 | 100 | 97 |
| Cuidado insuficiente | 4 | 24 | 184 | 2 | 3 | 36 | 44 | 7 | 0 | 77 | 25 |

Nota MP é a nota lógica de marcha picada. Esp. MP é a nota da especialização. O potencial alto terminou com 86 de resistência, ante 72 do regular com as mesmas 28 sessões e 1.288 XP. A especialização em marcha chegou a 44, ante 3 do regular. O perfil excessivo concluiu 7 de 42 tentativas. O perfil sem manejo concluiu quatro sessões e terminou com 25 de hidratação. Esses resultados servem à calibragem provisória.

A primeira rodada revelou que atender alimentação apenas no início do dia bloqueava parte da agenda regular. A rotina simulada passou a alimentar entre sessões quando necessário. A curva de ganho foi ajustada para que potencial alto e mediano se distinguissem já na intensidade leve. A execução final repetida produziu a mesma tabela.

## Recompensas e snapshots

O término prepara a nova sessão e seus ganhos antes de chamar o serviço de cuidados. `HorseCare` projeta necessidades e custo e chama o registro com os vitais esperados. A gravação síncrona do registro confirma a revisão anterior, publica vitais e XP e grava a sequência premiada. Cuidados e treino publicam dados preparados após essa confirmação. Um erro de validação antes da gravação deixa a sessão ativa e preserva a recompensa, o XP, o custo e o histórico anteriores.

O registro continua lendo o snapshot versão 1, agora com `trainingReward` opcional. Cavalos anteriores começam com revisão zero e preservam o XP já registrado. O snapshot de treino versão 1 confirma XP e revisão antes de restaurar. Um par de snapshots desalinhado é rejeitado, inclusive quando o XP já atingiu seu teto e a última conclusão só concedeu outros efeitos. A persistência durável precisa salvar registro, cuidados e treino sob uma mesma revisão. DataStore, remotes, UI e montaria no Roblox Studio continuam pendentes.
