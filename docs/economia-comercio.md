# Economia, mercado e comércio

## Moeda e parâmetros provisórios

A moeda virtual usa o identificador `SEL`. Cada valor é um inteiro na menor unidade monetária. O saldo inicial só é concedido na criação da carteira. O servidor confirma a identidade e determina os preços de estoque e os valores das recompensas. A moeda fica restrita ao jogo.

| Parâmetro | Padrão |
| --- | --- |
| Saldo inicial | 2.000 SEL |
| Saldo máximo | 1.000.000 SEL por carteira |
| Limites | 50.000 SEL por transação e 25.000 SEL por anúncio de cavalo |
| Taxa comercial | 4% sobre compras de cavalos e ofertas bilaterais, arredondada para baixo na menor unidade. A taxa sai do total recebido pelo vendedor. |
| Histórico apresentado | 24 registros mais recentes por carteira |
| Oferta bilateral | Expiração em 900 segundos |
| Revenda ao NPC | Metade do preço de compra, arredondada para baixo. Uma instância durável vale `max(1, floor(revenda × (0,1 + 0,9 × durabilidade / máximo)))`. |

Os preços centralizados em `MarketRules` complementam categoria, comércio e durabilidade do `ItemCatalog`. Cada item tem limite por operação e disponibilidade no NPC. O `Inventory` continua impondo capacidade e limite por tipo. Exemplos em SEL são feno 12/6, cabresto 45/22 e sela de trilha 270/135 para compra e revenda em estado novo. Capacete está disponível na loja e bloqueado para revenda e comércio. O martelo está fora do estoque de compra no piloto. Os valores são de balanceamento do jogo.

## Carteiras e loja

| Operação de servidor | Contrato |
| --- | --- |
| `createWallet(owner)`, `balance(owner)`, `canAfford(owner, amount)`, `history(owner)` | Criam uma carteira uma vez, consultam saldo, verificam capacidade e projetam o histórico. |
| `credit(owner, requestId, source, eventId, amount)` | Concede renda autorizada. Identidade do pedido protege reenvio. A combinação de proprietário, fonte e evento impede repetir a recompensa com outro pedido. |
| `debit(owner, requestId, purpose, amount)` | Registra despesa autorizada depois de validar o saldo. |
| `transfer(owner, requestId, recipient, amount)` | Transfere saldo entre duas carteiras, com validação do saldo disponível e do teto do destinatário. |
| `quote(itemId)`, `buyItem(owner, requestId, itemId, quantity)` | Consultam e compram pelo preço do servidor. O inventário precisa aceitar a totalidade. |
| `sellItem(owner, requestId, itemId, quantity, instanceId?)` | Vende uma pilha ou uma instância fora dos slots de equipamento, com propriedade, conservação e comércio verificados. |

As chaves de receita preparam atividade rural, serviços de treinamento e cobertura, competições, missões e comércio autorizado. A emissão do crédito fica sob controle de quem comprovar o evento no servidor. As chaves de despesa cobrem treinamento, reprodução, transporte, manutenção, melhorias e inscrição. Alimentação, equipamento, higiene e cuidados veterinários usam compras de itens. Os serviços futuros poderão usar esses contratos quando estiverem disponíveis.

## Avaliação e mercado de cavalos

A estimativa arredonda para baixo `(base + trabalho + traços + outros) × estágio × bem-estar` e limita o resultado a 100–6.000 SEL. No padrão, a base é 750 com bônus de raça de 250 para Mangalarga Marchador. Os fatores de estágio são 0,45 para recém-nascido, 0,60 para potro, 0,80 para jovem, 1,00 para adulto e 0,65 para idoso. O bem-estar é `0,45 + 0,40 × saúde/100 + 0,15 × condição corporal/100`.

- Trabalho soma `9 × nível + sqrt(XP) + 2 × melhor especialização + 2 × melhor nota de andamento`, com limites por componente e teto de 570.
- Traços somam `2 × potencial médio + 2 × confiança + condicionamento + 15 × ancestrais confirmados até a segunda geração`, com limite de seis ancestrais. O potencial médio usa aptidão, velocidade, resistência e agilidade.
- Outros incluem ajustes cosméticos pequenos de pelagem, temperamento e elegibilidade reprodutiva. O sexo recebe ajuste neutro no piloto. Histórico de competições e fertilidade comprovada poderão ser ligados a dados oficiais futuros. Ajustes cosméticos ficam na estimativa econômica.

A estimativa é informativa. O vendedor define o preço do anúncio dentro do teto. Compra e revenda imediata no mesmo preço têm custo de taxa no mercado. A revenda ao NPC de cavalos está fora do piloto.

| Operação | Contrato |
| --- | --- |
| `estimateHorse(owner, horseId)` | Consulta as fontes oficiais de registro, genética, saúde, crescimento e treino. |
| `listHorse(owner, requestId, horseId, price)`, `listings()` | Registram um anúncio aberto por cavalo e consultam anúncios abertos. |
| `cancelListing(owner, listingId)`, `buyHorse(owner, requestId, listingId)` | Exigem vendedor no cancelamento e comprador distinto na compra. A liquidação revalida propriedade, disponibilidade, saldos e aptidão de venda. |

O registro mantém ID, linhagem, idade, pelagem, vitais, confiança e XP. Os históricos de cuidados e treinamento continuam associados ao mesmo ID. O novo proprietário recebe o genótipo portátil e consulta a linhagem, inclusive ancestrais registrados fora do plantel. O histórico reprodutivo concluído continua consultável pelo proprietário atual e a proveniência permite restaurar os registros históricos. A janela estral no novo plantel volta a seguir seu histórico local. A venda é bloqueada durante prenhez ativa de qualquer progenitor, recuperação reprodutiva, tratamento em recuperação, sessão de treino ou equipamento equino associado. As verificações usam o estado lógico atual, e o antigo vendedor perde acesso de proprietário imediatamente após a venda.

## Comércio bilateral

`offer(seller, requestId, buyer, itemId, quantity, instanceId?, price)` registra o consentimento inicial do vendedor para uma pilha de um tipo ou uma instância. `getOffer(actor, offerId)` retorna a oferta e indica expiração apenas às partes. `reviseOffer(seller, offerId, expectedVersion, itemId, quantity, instanceId?, price)` altera os termos e avança a versão. `acceptOffer(buyer, requestId, offerId, version)` é a confirmação do comprador para termos exatos. `cancelOffer(actor, offerId, version)` permite que qualquer parte encerre a oferta aberta.

O piloto faz a reserva lógica apenas durante a liquidação. Antes da confirmação, o estoque pode ser usado normalmente. Na conclusão, saldo, titularidade, quantidade, capacidade, disponibilidade e revisões são verificados juntos. Uma instância transferida preserva ID e durabilidade. Lotes com múltiplos tipos, troca de cavalo por cavalo e recursos em custódia durante negociação ficam para um contrato posterior. A transferência de SEL é uma operação separada e restrita ao servidor.

## Atomicidade e reconciliação

O domínio serializa a confirmação em memória. O servidor prepara todos os saldos antes de entregar o item ou transferir o cavalo. Os adaptadores operam de forma síncrona, verificam antes de publicar e não executam tarefas externas durante a confirmação. A etapa de publicação usa somente atribuições dos valores preparados, o que dispensa compensação monetária em falhas de validação, entrega ou transferência. Solicitações repetidas com o mesmo conteúdo retornam o recibo anterior. Alterar parâmetros exige novo identificador válido.

O snapshot econômico versão 1 guarda política inicial, carteiras, recibos, anúncios, ofertas, versões e estados. A restauração reprocessa o journal e confere os saldos declarados, chaves de eventos e ligações entre negociações e recibos. A consulta de histórico é limitada. O journal completo do piloto permanece como índice de idempotência.

Inventários da etapa acrescentam revisão comercial opcional em snapshots versão 1. Cavalos acrescentam proveniência de venda e proprietários anteriores. A reconciliação compara essas revisões e o último identificador de venda com os registros econômicos. Se o estoque ou a propriedade estiverem adiantados, a restauração rejeita a revisão incompatível. Carregue primeiro os registros dos ativos, depois a economia. Para DataStore entre servidores, a etapa futura precisa de revisão durável, confirmação condicionada à versão, idempotência persistida e recuperação das transações por estado. As garantias verificadas aqui são de execução Luau em memória. Os adaptadores e remotes aguardam testes no Roblox Studio.

## Simulação reproduzível

Execute `luau scripts/simulate-economy.luau` na raiz. Cada cenário começa com 2.000 SEL em cada uma de duas carteiras. Bloqueios contam tentativas rejeitadas. Os reenvios que devolveram o recibo original são verificados separadamente.

| Perfil | Carteira A | Carteira B | Variação conjunta | Bloqueios | Operações do cenário |
| --- | ---: | ---: | ---: | ---: | --- |
| Iniciante | 1985 | 2000 | -15 | 0 | Receita rural de 150, dez fenos e um cabresto |
| Criador | 2132 | 1550 | -318 | 0 | Despesas de 300, venda do potro por 450 com taxa de 18 |
| Treinador | 2044 | 2000 | +44 | 0 | Serviço simulado de 120 vinculado ao treino, custo e aveia de 76 |
| Comerciante | 2154 | 1840 | -6 | 0 | Venda bilateral de couro por 160, taxa de 6 |
| Despesas excessivas | 180 | 2000 | -1820 | 1 | Desembolsou 1.820 e tentou gastar mais 250 |
| Revenda repetida | 1740 | 1800 | -460 | 0 | Dez ciclos no NPC com replay e cinco idas e voltas do mesmo cavalo |

Na revenda repetida, dez compras e revendas ao NPC retiraram 60 SEL. Cinco ciclos de ida e volta do mesmo cavalo a 1.000 SEL retiraram outros 400 em taxas. Os reenvios não acrescentaram estoque. O cenário excessivo manteve saldo de 180 depois de bloquear uma compra de 250. Os resultados orientam o piloto e dependem dos parâmetros e das agendas descritas.

[Piloto de mercado em memória](fase20-equestrian-career.md) · [Contrato de leilões](auction-system.md).
