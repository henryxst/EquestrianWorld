# Exploração, encontros e domesticação

## Regiões fictícias

O catálogo descreve populações fictícias de Mangalarga Marchador para o jogo. Os números são pesos de aparecimento e parâmetros de balanceamento. A região descreve bioma, ambiente, população, acesso, capacidade e renovação. A validade de um encontro é de 600 segundos em todas as regiões do piloto.

| Região | Bioma | Capacidade | Intervalo entre gerações | Comum / incomum / raro / épico / lendário | Acesso |
| --- | --- | ---: | ---: | --- | --- |
| Campos do Horizonte | Campos | 3 | 90 s | 70 / 20 / 8 / 1 / 1 | Padrão |
| Pastagens da Colina | Pastagens | 3 | 100 s | 73 / 19 / 6 / 1 / 1 | Padrão |
| Mata das Nascentes | Florestas | 2 | 130 s | 64 / 23 / 10 / 2 / 1 | Padrão |
| Serra da Neblina | Montanhas | 2 | 160 s | 58 / 25 / 12 / 4 / 1 | Controlado pelo servidor |
| Vale das Águas | Vales | 2 | 120 s | 69 / 21 / 8 / 1 / 1 | Padrão |
| Chapada do Capim Dourado | Cerrado | 2 | 150 s | 61 / 24 / 11 / 3 / 1 | Padrão |
| Planície do Sol | Planícies | 3 | 100 s | 72 / 19 / 7 / 1 / 1 | Padrão |
| Vargem Rural | Áreas rurais | 2 | 130 s | 75 / 17 / 6 / 1 / 1 | Padrão |
| Refúgio das Pedras Claras | Especial | 1 | 240 s | 50 / 27 / 16 / 5 / 2 | Controlado pelo servidor |

O servidor pede a geração e o domínio aplica o limite global de oito encontros, as capacidades locais e os prazos. A renovação usa a sequência monotônica persistida. O mesmo namespace, a mesma semente de servidor e o mesmo índice reproduzem o mesmo sorteio para a mesma região. A raridade usa uma seleção ponderada separada das características do animal. Um exemplar lendário usa a mesma regra de potencial e de condição física dos demais.

Cada encontro fixa um ID de animal, sexo, data de nascimento, temperamento, altura, peso, saúde e energia. A geração usa o catálogo de raça e o módulo de genética existente, com as pelagens base alazão, preto e castanho. O piloto gera adultos de 4 a 18 dias de jogo. Após a aquisição, a idade e as projeções de crescimento continuam vindo do registro e dos serviços existentes.

## Contrato de servidor

| Operação | Regra |
| --- | --- |
| `spawn(region)`, `list(region)`, `get(id)` | Geram por decisão de servidor, listam encontros ativos e entregam uma projeção do encontro. A futura camada de apresentação deve aplicar acesso regional à listagem. |
| `begin(owner, id)` | Reserva um animal para um jogador por até 100 s desde a última ação válida, limitado pela validade do encontro. Cada jogador pode manter uma reserva. |
| `action(owner, id, leaseVersion, sequence, comando)` | Confere versão da reserva e próxima ação. O intervalo padrão é de 4 s, com posição, presença e visibilidade fornecidas por um adaptador de servidor. |
| `finish(owner, id, leaseVersion, sequence)` | Valida a prontidão e a capacidade do plantel. Confirma uma aquisição por encontro. Reenvio da mesma aquisição retorna o recibo original. |
| `cancel(owner, id, leaseVersion)`, `disconnect(owner)` | Liberam reservas e reiniciam a confiança temporária. Quando o cavalo já consta no registro, a intenção permanece recuperável pelo dono. |
| `acquisition(owner, id)`, `snapshot()`, `restore(value)` | Consultam recibo autorizado e gravam ou restauram o estado versionado. |

Primeiro, o jogador observa a até 40 unidades. A aproximação ocorre a até 24 e depende da observação e do nível de medo. Acalmar exige aproximação anterior e distância de até 12 unidades. Aguardar ou recuar reduz medo sem conceder confiança. Um movimento brusco aumenta medo e estresse e reduz confiança. A partir de 78 de medo, o animal entra em fuga por 20 s e uma familiarização iniciada é interrompida. São regras de interação do jogo.

Os estados projetados são livre, alerta, desconfiado, assustado, em fuga, curioso, receptivo, em domesticação e domesticado. Medo inicial em Campos é 18 para dócil, 38 para desconfiado e 55 para assustado. O ambiente pode elevá-lo. Medo, curiosidade, receptividade, confiança e estresse ficam em 0–100. O medo recupera 0,15 pontos por segundo por padrão. A confiança do encontro pertence à reserva. A captura inicializa a confiança permanente com 40% dela, arredondados para baixo.

O padrão exige duas aproximações, duas interações calmas, início explícito da domesticação e pelo menos duas familiarizações. A conclusão exige 30 s desde o início, confiança de pelo menos 70, medo de até 32, receptividade de pelo menos 20 e cabresto reutilizável ainda na bolsa. Feno, maçã e cenoura são opcionais. Cada oferta consome uma unidade e concede 12 pontos de confiança, com até duas ofertas por reserva. A recuperação, o limiar de confiança, o número de familiarizações, as ofertas, os intervalos e os limites são parâmetros ajustáveis.

O plantel usa uma dependência de capacidade, com padrão de oito cavalos no adaptador. Cada jogador pode adquirir até dois animais por dia UTC. A captura preserva idade, sexo, pelagem, genética e condição física prevista. Saúde, energia e confiança inicial são publicadas no registro. O histórico de propriedade e o identificador da última negociação indicam compras e transferências. `birthId` indica nascido no plantel. `captureOrigin` indica captura e preserva região, encontro, dono original e momento da aquisição mesmo após revenda. Aquisições por eventos poderão adicionar outra origem.

## Persistência e falhas

O snapshot versão 1 guarda encontros, semente, sequência, prazos regionais, reservas, estados e recibos. O histórico de eventos mantém até 24 entradas por padrão. Os recibos de aquisição preservam os limites diários e protegem contra replay mesmo depois que um evento sai do histórico. Na leitura, o domínio verifica os genes persistidos contra a geração determinística daquele encontro e preserva o resultado, sem um novo sorteio.

O inventário registra um recibo de alimentação por encontro, reserva e ação. Se o estoque for salvo primeiro, repetir o pedido aplica a mesma alimentação sem debitar outra unidade. Um pedido incompatível com o alimento já debitado é rejeitado. O registro de cavalos deduplica pelo ID de captura. Uma intenção pendente confirma o mesmo cavalo se o registro já estiver presente e completa genética e cuidados quando necessário. Uma restauração anterior à intenção que encontre o registro adiantado é recusada. Para persistência futura, salve as revisões de encontro, inventário, registro, genética e cuidados em conjunto e preserve as chaves idempotentes.

A reserva e os efeitos verificados operam em Luau no mesmo processo. A fonte de acesso e presença da produção deve usar dados autorizados do servidor Roblox. Física, pathfinding, mapas, remotes, sincronização entre servidores e DataStore aguardam integração e validação em runtime.

## Simulação e impacto econômico

Execute `luau scripts/simulate-capture.luau` na raiz. A simulação usa relógio e presença controlados. São cenários lógicos e uma amostra de 5.000 encontros em Campos com semente fixa. A aquisição não gera SEL. O mercado bloqueia o anúncio durante as primeiras 24 horas após a captura e exige genética e cuidados inicializados. Uma venda posterior segue a taxa do mercado anterior.

| Perfil | Medo inicial | Segundos | Ações | Fenos consumidos | Aquisições | Bloqueios |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| docil | 18 | 62 | 12 | 2 | 1 | 0 |
| desconfiado | 38 | 62 | 13 | 2 | 1 | 0 |
| assustado | 55 | 74 | 17 | 2 | 1 | 0 |
| Jogador paciente sem alimento | 38 | 62 | 14 | 0 | 1 | 0 |
| Jogador impaciente | 55 | 4 | 2 | 0 | 0 | 1 |
| Jogadores concorrentes | 38 | 62 | 14 | 2 | 1 | 2 |
| Exploração econômica repetida | 18 | 210 | 46 | 6 | 2 | 3 |

A captura emitiu 0 SEL. Repor o feno custou 72 SEL, a taxa de revenda retirou 36 SEL e a variação conjunta foi de -108 SEL.

| Raridade em Campos | Peso previsto | Ocorrências (5.000) | Frequência |
| --- | ---: | ---: | ---: |
| comum | 70% | 3501 | 70.02% |
| incomum | 20% | 1001 | 20.02% |
| raro | 8% | 399 | 7.98% |
| epico | 1% | 49 | 0.98% |
| lendario | 1% | 50 | 1.00% |
