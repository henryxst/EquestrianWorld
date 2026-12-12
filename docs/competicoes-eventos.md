# Competições, campeonatos e eventos equestres

A Etapa 11 implementa o piloto em Luau puro. Marcha picada, marcha batida, exposição morfológica, enduro e três tambores aceitam eventos, inscrições e julgamento lógico. Prova funcional, salto, adestramento, corrida e evento especial têm contratos de avaliação no catálogo. O servidor ainda recusa agendar essas cinco modalidades.

## Fontes efetivamente consultadas

Leitura em 11 de dezembro de 2026. Os PDFs da ABCCMM abaixo são os vinculados pelo portal da associação. Os documentos consultados da ABCCMM não traziam uma edição identificável na capa. Os critérios técnicos e as decisões de design do jogo aparecem em colunas distintas. [Portal de estatutos e regulamentos da ABCCMM](https://www.abccmm.org.br/estatutos.aspx)

| Fonte e trecho consultado | Aplicação no jogo |
| --- | --- |
| **ABCCMM — Regulamento Geral para Eventos Oficializados do Cavalo Mangalarga Marchador.** Art. 17 separa picada de batida. As seções de inscrições, categorias, admissão e julgamento distinguem marcha, morfologia, prova funcional e desclassificação. As pp. 53–54 descrevem gesto, comodidade, rendimento, adestramento, estilo e regularidade para o julgamento de marcha. [PDF](http://leia.abccmm.org.br/portal/regulamentos/regulamentoeventos.pdf) | Duas modalidades, perfis de pesos distintos, elegibilidade antes e durante a prova e impedimentos auditáveis. Os cortes de idade, experiência e nível são categorias próprias do jogo. |
| **ABCCMM — Padrão da Raça Mangalarga Marchador.** Seções de aparência e estrutura e seção IX, p. 4. O texto descreve quatro tempos e apoios alternados, com instantes de tríplice apoio. Na batida há predominância de apoios diagonais. Na picada há distribuição proporcional com possível predominância ligeira dos apoios laterais. [PDF](http://leia.abccmm.org.br/portal/regulamentos/padraodaraca.pdf) | As habilidades específicas e o potencial de cada marcha são separados. O piloto pontua sinais disponíveis em cadastro, genética e treinamento. Apoios, aprumos, amplitude e movimentos requerem dados visuais ou físicos em etapa futura. |
| **ABCCMM — Regulamento de Provas Esportivas** e **Regulamento de Provas Sociais.** Consultados o índice de modalidades, organização e regras de provas. [Provas esportivas](http://leia.abccmm.org.br/portal/regulamentos/regulamentoesportes/regulamentogeralesportes.pdf) · [Provas sociais](http://leia.abccmm.org.br/portal/regprovassociaisabccmm.pdf) | Contratos para eventos e avaliação funcional ficam disponíveis no catálogo para implementação futura. |
| **FEI — Endurance Rules**, 12ª edição, vigente desde 01/01/2024, com atualizações de 01/01/2026. Consultadas as inspeções veterinárias, recuperação e aptidão para continuar. [Índice oficial](https://inside.fei.org/fei/disc/endurance/rules) | O piloto usa o estado simulado de saúde, energia, hidratação, condicionamento, fadiga e ritmo. A equipe pode interromper uma participação. Não mede frequência cardíaca, percurso ou velocidade real. |
| **FEI — Jumping Rules**, 28ª edição, vigente desde 01/01/2026. Consultados os artigos 244 e 250–254 sobre faltas, penalidades e duração. [Índice oficial](https://inside.fei.org/fei/disc/jumping/rules) | O catálogo prepara força, coordenação, equilíbrio, controle, precisão e penalidades. Agendamento, obstáculos e cronômetro de salto ficam para integração futura. |
| **FEI — Dressage Rules**, 26ª edição, de 01/01/2023, com atualizações vigentes desde 01/01/2026. Consultadas as seções de execução e marcação dos movimentos. [Índice oficial](https://inside.fei.org/fei/disc/dressage/rules) | O catálogo prepara precisão, transições, controle, obediência, coordenação e equilíbrio. As notas lógicas não reproduzem reprises ou súmulas oficiais. |
| **NBHA — 2026 Season Official Rulebook**, capa com indicação de última atualização em janeiro de 2025. A seção de competição exige percurso em trevo, cronômetro eletrônico e prevê prova sem tempo válido para percurso incorreto ou derrubada de tambor. [Página oficial](https://nbha.com/official-rulebook/) · [PDF consultado](https://nbha.com/wp-content/uploads/2025/12/NBHA-Rulebook-2026-Edition.pdf) | O piloto desclassifica a violação de percurso. Faltas genéricas do simulador descontam pontos. O tempo é uma entrada de simulação identificada e não representa cronometragem do Roblox. |

## Eventos, categorias e autoridade

O organizador autorizado cria um ID, título, modalidade, região do catálogo de exploração, categoria, cinco marcos de agenda, limites de dois a 24 inscritos, taxa de 0 a 500 SEL e percentual de premiação de 0 a 75% das taxas retidas. A definição é congelada. O relógio injetável usa segundos de servidor e rejeita retrocessos.

O organizador inicia durante a janela prevista. Se não houver o número mínimo ou a janela tiver passado, o evento é cancelado com reembolso. O fluxo contém programada, inscrições abertas, inscrições encerradas, preparação, em andamento, em avaliação, finalizada e cancelada. Depois do início, interrupções são individuais. A avaliação só pode ser publicada no encerramento. A classificação final é somente leitura e alterações administrativas de resultados não existem neste piloto.

| Categoria interna | Limites |
| --- | --- |
| Iniciante | Nível de treinamento de 1 a 3 e até 300 XP. |
| Aberta | Nível de treinamento 4 ou superior. |
| Filtros adicionais | Raça cadastrada, sexo representado no registro, idade mínima/máxima, nível mínimo/máximo e especialização com pontuação mínima 20. As marchas exigem Mangalarga Marchador no piloto. |

Cavalos recém-nascidos ou potros não entram. As provas montadas exigem desenvolvimento de pelo menos 90%, aptidão de montaria segundo `Breeding` e sela válida pelo `Inventory`. A inscrição confirma a posse, guarda o marcador de transferência e reserva apenas um cavalo por conta e por evento. Há uma janela de uma hora entre provas do mesmo jogador ou cavalo. Desistência antes do fechamento devolve a taxa e encerra aquela inscrição. O servidor pode marcar desconexão e reconexão antes do encerramento. Abandono e intervenção do organizador ficam registrados e não são desfeitos por reconexão.

## Julgamento lógico e bem-estar

O perfil lê atributos de `HorseRegistry`, potencial de `Genetics`, desenvolvimento de `Breeding`, habilidades e recuperação de `HorseTraining` e condições de `HorseCare`. Saúde, fadiga, estresse, hidratação e energia são conferidos na inscrição, no início e antes do julgamento. A referência padrão exige saúde ≥70, energia ≥30, hidratação ≥45, fadiga ≤55, estresse ≤65, condição corporal ≥50 e gravidade ≤30. Enduro eleva os mínimos para 85 de saúde, 65 de energia, 70 de hidratação e 45 de condicionamento e reduz a fadiga admissível a 35. O organizador pode interromper uma prova simulada sem exigir que se espere pelo fim.

`CompetitionService.new` recebe um adaptador confiável de desempenho com precisão, ritmo e transições de 0 a 100, faltas de 0 a 10, abandono, violação de percurso e tempo **simulado** opcional de 10 a 120 segundos. O cliente ainda não tem rota de submissão. Um adaptador futuro precisa medir ações autenticadas, tempos, percurso e penalidades no servidor. Nenhuma das notas comprova habilidade do cavaleiro, biomecânica de marcha ou julgamento homologado.

| Modalidade | Pesos do jogo em % |
| --- | --- |
| Marcha picada | Regularidade 16, cadência 8, ritmo 8, equilíbrio 8, coordenação 8, conforto 12, controle 7, transições 7, condicionamento 7, potencial de picada 5, treino de picada 14. |
| Marcha batida | Regularidade 12, cadência 10, ritmo 10, equilíbrio 7, coordenação 11, conforto 7, controle 6, transições 6, condicionamento 10, potencial de batida 5, treino de batida 16. |
| Morfologia | Conformação genética 20, estrutura óssea genética 14, desenvolvimento 18, condição corporal 22, identificação racial 16 e apresentação 10. São aproximações a partir do cadastro. A validação de proporções visuais, aprumos e padrão anatômico exige um adaptador futuro com observações verificáveis. |
| Enduro | Resistência 21, condicionamento 20, energia 14, hidratação 15, saúde 10, ritmo 10 e recuperação calculada 10. |
| Três tambores | Velocidade 19, agilidade 21, aceleração aproximada 12, controle 18, precisão 16 e tempo de percurso simulado 14. |

Cada critério produz 0–10.000 centésimos. A média ponderada perde 2 pontos por falta comum ou 5 pontos em três tambores. Cinco faltas, abandono, violação de percurso ou tempo ausente em três tambores desclassificam. Posse inválida, falta de conexão ao fim ou condição incompatível também desclassificam. Resultados válidos ordenam por pontuação, penalidade menor, critérios prioritários da modalidade, inscrição mais antiga e ID do cavalo. O piloto é determinístico e dispensa aleatoriedade. A classificação agregada aceita filtros de modalidade e categoria e contabiliza o melhor resultado de cada cavalo por dia.

O esforço é aplicado por `HorseCare` uma vez por prova montada concluída e pelo ID do cavalo. Uma finalização comum consome até 10 pontos de energia e adiciona oito de fadiga. Enduro aplica até 22 de energia e 18 de fadiga. O estado do cavalo e o recibo do esforço permanecem juntos no snapshot de cuidados. Cavalos desclassificados e provas morfológicas não recebem desgaste no piloto.

## Prêmios, histórico, reputação e temporadas

Com o mínimo de classificados, a carteira distribui até a fração configurada das taxas ativas. O pódio recebe 60%, 30% e 10% do fundo com arredondamento para baixo. Sobras e taxas não reinjetadas saem da circulação. Não há bônus monetário por repetir uma prova, e o mesmo conjunto de contas não gera SEL líquido. Troféu, medalha e faixa são registros esportivos sem saldo ou item revendível. Pontos por evento valem 10, 6 e 3 no pódio, e um para os demais classificados quando há quórum.

O campeonato agrega de duas a dez etapas do mesmo organizador, modalidade e categoria. A última é a final. Para ganhar o título, o conjunto jogador–cavalo deve pontuar em pelo menos uma seletiva e na final. Entre elegíveis, decide a soma de pontos, a melhor colocação na final, o ID da conta e o ID do cavalo, nessa ordem. Campeão e reservado campeão são derivados dos resultados congelados. A venda mantém o histórico e os títulos por cavalo e as conquistas pessoais continuam com seus respectivos jogadores.

O painel do haras contabiliza dois pontos de participação competitiva, quatro por vitória em vez de dois, mais um para a propriedade do criador quando houver origem identificável e mais dois para o haras do campeão. A propriedade associada ao criador é a que existia na inscrição. Nos nascimentos, o criador deriva do proprietário original registrado. A atribuição distingue o criador e a propriedade do competidor e não comprova o local físico do parto. Reputação fica limitada a seis por dia e a 100 no total. A avaliação em SEL acrescenta até 800 antes de aplicar os limites de mercado e os fatores de maturidade e saúde. O cálculo usa até 135 SEL por dia de vitória ou 45 por outro resultado competitivo, mais 100 por título. A especialização já compõe a avaliação do mercado e não é contada duas vezes.

## Snapshots e integração futura

`Competitions` controla eventos, inscrições e campeonatos em memória. O snapshot v1 inclui agenda, entradas, restrições de partida, notas detalhadas e estados de avaliação e publicação. Classificações, títulos, histórico e reputação são derivados desses resultados. Na recuperação, as notas salvas não são recalculadas com a saúde, o treino ou o adaptador atuais. O restauro verifica dimensões, vínculos, totais de critérios, classificação derivada e recibos de inscrição. A carga de HorseRegistry, HorseCare, Inventory e Economy precede a de competições.

Taxa, reembolso e prêmio usam chaves distintas, estáveis e vinculadas à carteira. Repetição consulta os recibos oficiais. O teste de uma falha durante o pagamento de prêmio mostrou que o estado pode ficar em avaliação com parte das recompensas confirmada. Após restaurar, a finalização retoma os recibos sem consumir esforço duas vezes. Cancelamentos retomam reembolsos pendentes. Reembolsos já confirmados também corrigem entradas antigas ainda marcadas como ativas. Os testes verificam falhas em memória e snapshots compatíveis. Uma interrupção entre duas gravações externas, antes de persistir a inscrição, ainda exige salvamento coordenado de perfil e carteira na etapa de persistência integrada.

O adaptador de servidor é acionado por configuração confiável de organizadores e agenda. Interfaces, remotes, sincronização entre servidores, DataStore, execução no Roblox Studio, percurso físico e animações estão fora da etapa. A simulação CLI usa perfis e desempenho injetados.

## Simulação reproduzível

| Perfil | Categoria | Marcha picada /100 | Marcha batida /100 |
| --- | --- | ---: | ---: |
| Iniciante | Iniciante | 26.90 | 28.06 |
| Genética alta, pouco treino | Iniciante | 29.55 | 30.71 |
| Bem treinado | Aberta | 67.52 | 67.55 |
| Especialista em picada | Aberta | 78.49 | 66.61 |
| Especialista em batida | Aberta | 66.79 | 78.53 |
| Fatigado | Aberta | recusado (condicao) | recusado (condicao) |
| Tentativa de explorar premiação | Aberta | DQ (faltas) | DQ (faltas) |
Duas inscrições de 100 SEL, 135 SEL pagos, redução líquida de 65 SEL, reputação do vencedor 4.
A segunda inscrição pela mesma conta foi recusada. Repetir a finalização preservou os saldos.

[Mostra local e teste de dois clientes da Fase 20](fase20-equestrian-career.md#revisão-no-studio).
