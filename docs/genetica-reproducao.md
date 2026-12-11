# Genética, reprodução e crescimento

## Modelo e fontes de estado

- `HorseRegistry` mantém ID, proprietário, raça, sexo, nascimento, pelagem de cadastro, pai, mãe e vitais. O campo opcional `birthId` vincula uma gestação a um único potro. Os atributos do perfil continuam separados dos potenciais herdáveis.
- `HorseCare` fornece a condição corporal da última avaliação. Antes de oferecer uma cobertura, a integração de jogo deve atualizar os cuidados no ambiente conhecido pelo servidor.
- `Genetics` valida e cruza genótipos e projeta a pelagem base. `Breeding` guarda genótipos dos fundadores, gestações e tentativas, consulta o pedigree e projeta o crescimento. `BreedingService` injeta relógio, sorteio, IDs, catálogo racial e os serviços existentes.

## Pelagem e potencial

| Loci | Expressão no piloto |
| --- | --- |
| Extension `e/e` | Alazão, independentemente dos alelos Agouti. |
| Extension com `E` e Agouti `a/a` | Preto. |
| Extension com `E` e Agouti com `A` | Castanho. |

Cada locus armazena a contribuição paterna e a materna. O servidor escolhe uma cópia parental por locus com chances iguais para as duas cópias. O piloto não introduz mutações. Os IDs internos correspondem às três cores base. O catálogo libera explicitamente essas cores para o Mangalarga Marchador no piloto, sem presumir a mesma distribuição ou o mesmo conjunto para outras raças. Pelagens com Grey, Cream, Dun, rosilho, manchas e nomes regionais como baio exigem mapeamento e regras próprias. Palomino, buckskin, cremelo, perlino e tordilho ficam para esses incrementos.

O potencial de altura, massa, conformação, estrutura óssea, aptidão, resistência, velocidade, agilidade, temperamento, marcha picada e marcha batida é a média parental arredondada com variação inteira uniforme de até ±6 pontos ou unidades no padrão. O domínio limita altura a 110–180 cm, massa a 250–650 kg e os demais potenciais a 0–100. São parâmetros de jogo, sem estimativa de herdabilidade ou garantia de marcha. Predisposição, crescimento e desempenho observado ou adquirido permanecem separados.

Para um cavalo anterior à Etapa 6, `enroll` cria uma vez uma configuração compatível com a pelagem registrada. A origem `simulated_founder` indica alelos simulados, inclusive o Agouti mascarado do alazão. A velocidade, a resistência e a agilidade adquiridas do perfil ficam fora desse cálculo. Código servidor também pode fornecer um genótipo inicial validado, com origem `server_assigned`. Pelagens fora do piloto permanecem sem genótipo inferido. Um potro recebe o genótipo da gestação e fica impedido de recadastro.

## Ciclo, cruzamento e parto

| Parâmetro padrão | Valor de gameplay |
| --- | --- |
| Estágios cronológicos | Recém-nascido até 6 h, potro até 1 dia, jovem até 3 dias, adulto até 30 dias e idoso a partir de 30 dias. |
| Período estral | Ciclo de 8 h com variação estável por ID de até 30 min e janela receptiva inicial de 2 h. |
| Gestação e recuperação | 2 dias até o parto e 8 h até o novo ciclo da égua, medidos em tempo de jogo. |
| Cobertura | Intervalo de 1 h tanto para a égua quanto para o garanhão. A sequência de tentativa é por égua e começa em 1. |
| Aptidão para reprodução | Saúde ≥70, condição corporal ≥55, idade dentro da faixa adulta e desenvolvimento ≥90%. |
| Fertilidade simulada | Probabilidade-base de 0,80 vezes um fator de 0,50 a 1 segundo a menor condição corporal dos progenitores. |

O pedigree usa pai e mãe oficiais e retorna ancestrais e descendentes por menor distância. A consulta detecta ciclos. O servidor bloqueia relações diretas a qualquer profundidade conhecida e ancestrais compartilhados a até duas gerações de cada lado por padrão. Parentes desconhecidos aparecem pelo ID quando disponível, sem inventar ascendência. A regra de bloqueio mede proximidade da linhagem registrada. Um coeficiente de consanguinidade exigiria outro modelo e dados mais completos.

Cobertura exige garanhão e égua da mesma raça e do mesmo proprietário. Uma tentativa aceita entra no histórico, mesmo sem prenhez. O cio é calculado sob demanda pela idade, pelo parto mais recente e pelo intervalo configurado. A gestação guarda ID, progenitores, sexo, genótipo, início e previsão. O estado é projetado como em curso, pronta para parto ou concluída. A avaliação inclui um lembrete de acompanhar saúde e condição corporal. A etapa usa gestações de um único potro e segue sem perda gestacional aleatória.

O servidor registra o parto pelo `birthId`. A repetição retorna o potro existente. Uma falha antes do registro mantém disponível o mesmo plano. Uma falha depois do registro pode ser recuperada pela identidade já persistida. O registro inicia os vitais e a idade do recém-nascido e associa a linhagem. A camada que apresenta os cuidados pode inicializar `HorseCare` para o potro antes de liberar elegibilidades. Serviços de cobertura entre jogadores ficam para um contrato com consentimento e validação de ambos os proprietários.

## Crescimento e persistência

A idade sempre vem de `bornAt`. A projeção usa a idade para a altura e combina idade e condição corporal para maturação e massa. O nascimento começa em 60% da altura e 11% da massa potencial. A maturação varia com condição corporal e o peso atual pode variar sem reduzir a altura. O domínio retorna estágio, desenvolvimento, dimensões e elegibilidade para treino, montaria e reprodução. Treino, movimento e crescimento visual ficam para as etapas de integração.

O snapshot de reprodução versão 1 guarda fundadores, tentativas e gestações imutáveis. A restauração valida propriedade, referências, sexo, datas, intervalos, ciclo, ancestrais, transmissão de alelos e intervalo dos potenciais. O registro restaura o índice de nascimentos a partir de `birthId`. Carregue registro e cuidados antes de oferecer operações de reprodução. Salve o conjunto na mesma revisão lógica. Um registro de parto adiantado em relação ao snapshot de gestação é reconciliável se a gestação correspondente estiver presente. DataStore e gravação coordenada entre snapshots seguem pendentes.

## Referências efetivamente consultadas

- O Veterinary Genetics Laboratory da UC Davis descreve a relação entre Extension, pigmento vermelho e preto, e o efeito de Agouti sobre a distribuição de pigmento preto. O piloto usa apenas `E/e` e `A/a`. [Red Factor](https://vgl.ucdavis.edu/test/red-factor-horse) · [Agouti](https://vgl.ucdavis.edu/test/agouti-horse) · [Guia de pelagens](https://vgl.ucdavis.edu/resources/horse-coat-color)
- O artigo técnico da Equine-Reproduction.com descreve o ciclo da égua, a receptividade e a variação temporal. Davies Morel, Newcombe e Holland observaram média de 344,1 dias e variação de duração em éguas Puro-Sangue Inglês. Trata-se de resultado da população estudada. O prazo do jogo é acelerado. [Ciclo estral](https://equine-reproduction.com/articles/mares/estrous-cycle) · [Resumo do estudo de gestação no PubMed](https://pubmed.ncbi.nlm.nih.gov/12417119/)
- A revisão de Rogers, Gee e Dittmer discute medidas distintas de crescimento e maturação óssea. Makvandi-Nejad e colaboradores analisaram loci associados à variação de porte equino. Os resultados não servem de calibração para a fórmula de jogo. [Crescimento e maturidade esquelética](https://www.mdpi.com/2076-2615/11/12/3402) · [Variação genética de porte](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0039929)
- A ABCCMM apresenta a origem do Mangalarga Marchador e as modalidades de marcha picada e batida. O estudo morfométrico da raça encontrou estimativas diferentes de herdabilidade para as medidas avaliadas. O piloto separa as predisposições de marcha de qualquer previsão individual de desempenho. [ABCCMM](https://www.abccmm.org.br/araca) · [Estudo morfométrico, com resumo consultado no OpenAlex](https://openalex.org/W3146069241)
