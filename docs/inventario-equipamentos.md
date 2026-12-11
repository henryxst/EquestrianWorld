# Contratos de inventário e equipamentos

O catálogo público em `src/shared/catalog/ItemCatalog.luau` define tipos de item com IDs estáveis. Cada definição tem nome e descrição em português, categoria, subcategoria, raridade, limites e sinalização para comércio futuro. Equipamentos configuram destino, slot e, quando necessário, raça compatível. Durabilidade máxima e referência visual são opcionais. O catálogo piloto usa parâmetros de jogo e referências visuais ainda vazias.

| Grupo | Itens piloto | Subcategorias previstas |
| --- | --- | --- |
| Equipamento equino | Sela de trilha, sela para Marchador, cabeçada de couro, manta de algodão e cabresto de corda | Selas, cabeçadas, rédeas, cabrestos, mantas, estribos, barrigueiras, caneleiras, proteções e acessórios. |
| Alimentação | Feno, capim, ração, aveia, cenoura, maçã e suplemento | Feno, capim, ração, aveia, cenoura, maçã e suplementos. |
| Cuidados | Escova macia, limpador de casco e kit de cuidados | Escovas, raspadeiras, limpadores de casco, shampoo, higiene e itens veterinários. |
| Equipamento do cavaleiro | Capacete de trilha, chapéu de campo e botas de montaria | Capacetes, botas, luvas, calças, camisas e chapéus. |
| Outros | Madeira, couro, martelo, pano de limpeza e porção de água | Recursos, materiais, ferramentas e consumíveis. |

## Inventário em memória

O módulo `Inventory` recebe catálogo, gerador de IDs e consulta de raça por proprietário. Essas dependências são síncronas, com configuração estável durante a vida do serviço. `InventoryService` conecta o catálogo central, o gerador Roblox e o `HorseRegistryService` existente. Os testes de Luau usam o `HorseRegistry` real com dependências controladas.

Cada proprietário tem uma bolsa com capacidade de 1 a 200 espaços. Uma pilha ou um item individual na bolsa ocupa um espaço. Equipamentos e ferramentas duráveis usam IDs individuais. Um item equipado libera seu espaço na bolsa e ainda conta no limite total por tipo de item. O mesmo ID de instância representa o item na bolsa, no cavalo e no cavaleiro.

| Operação do servidor | Contrato |
| --- | --- |
| `create(owner, capacity)` | Cria uma bolsa vazia e rejeita reinicialização. |
| `add(owner, itemId, quantity)` | Completa pilhas de mesmo tipo antes de abrir novas. Para itens individuais, cria um ID por unidade e retorna os IDs em ordem de geração. |
| `remove(owner, itemId, quantity)` | Remove de trás para frente nas pilhas daquele tipo. Uma quantidade indisponível preserva a bolsa. |
| `removeIndividual(owner, instanceId)` | Remove uma instância específica da bolsa. Se estiver equipada, é preciso desequipar primeiro. |
| `quantity(owner, itemId)`, `has(owner, itemId, quantity)` | Consultam o estoque disponível na bolsa. |
| `list(owner)` | Retorna pilhas ordenadas por tipo e instâncias da bolsa ordenadas por ID. As listas são independentes e suas entradas são congeladas. |
| `splitStack(owner, itemId, stackIndex, quantity)` | Move parte da pilha selecionada para uma nova pilha, usando mais um espaço. |
| `mergeStacks(owner, itemId, sourceIndex, destinationIndex)` | Move a quantidade que couber para outra pilha do mesmo tipo e retorna a quantidade movida. Remove a pilha de origem se ela esvaziar. |

Proprietários são IDs de usuário positivos e seguros. IDs textuais seguem o padrão alfanumérico do `HorseRegistry`, e quantidades são inteiras positivas e finitas. Índices de pilha são locais ao tipo de item, começam em 1 e podem mudar ao remover ou juntar pilhas. Uma futura interface deve resolver esses índices contra o estado atual do servidor.

## Equipamento e integração visual

| Operação do servidor | Contrato |
| --- | --- |
| `equipHorse(owner, horseId, instanceId, replace?)` | Confirma propriedade da instância e do cavalo, destino, raça e slot. O vínculo guarda apenas o ID lógico do cavalo. |
| `equipPlayer(owner, instanceId, replace?)` | Equipamento do cavaleiro na mesma conta do inventário. |
| `unequipHorse(owner, horseId, slot)`, `unequipPlayer(owner, slot)` | Devolvem o item à bolsa se houver espaço. Uma rejeição preserva o vínculo anterior. |
| `getHorseEquipment(owner, horseId)`, `getPlayerEquipment(owner)` | Retornam uma projeção independente por slot. A consulta de cavalo exige propriedade. |

Cada slot aceita uma instância por cavalo ou cavaleiro. Com `replace = true`, a instância nova sai da bolsa e a anterior ocupa a vaga liberada. As duas alterações preservam ID e durabilidade. O catálogo define o destino e o slot a partir do tipo de item.

Slots equinos ativos no piloto são `saddle`, `bridle`, `saddle_pad` e `halter`. Os demais candidatos à integração visual são `reins`, `stirrups`, `girth`, `leg_boots`, `protection` e `horse_accessory`. Para o cavaleiro, o piloto usa `head` e `feet`, com `hands`, `legs` e `torso` previstos. Capacete e chapéu compartilham `head`. Os nomes são chaves lógicas para futura resolução de modelos e attachments.

## Consumo pelo serviço de cuidados

`getIndividual(owner, instanceId)` consulta uma ferramenta individual disponível na bolsa. Os [cuidados do cavalo](saude-e-cuidados.md) usam a consulta para ferramentas reutilizáveis e `remove` para consumíveis. Na Etapa 5, seis definições foram adicionadas ao catálogo, mantendo a leitura dos snapshots versão 1.

## Snapshot e integrações futuras

`snapshot(owner)` emite tabelas versionadas com proprietário, capacidade, pilhas e instâncias, incluindo localização e durabilidade. `restore(owner, snapshot)` aceita apenas um inventário ainda ausente e valida versão do esquema, versão do catálogo, proprietário, limites, formato, localização, IDs e slots. O registro de cavalos do servidor precisa ser carregado primeiro. Uma rejeição preserva os inventários ativos e deixa o proprietário apto a receber um snapshot válido. A versão inicial é 1 para esquema e catálogo. Mudanças incompatíveis exigirão migração explícita.

| Integração futura | Ponto de ligação |
| --- | --- |
| Saúde, alimentação e higiene | Consultar e consumir estoque em cuidados, conforme o contrato acima. O desgaste continua para integração futura. |
| Treinamento | Consultar os IDs de itens equipados no cavalo e no cavaleiro. |
| Economia e comércio | Usar IDs estáveis e a sinalização de comércio. Coordenar concessão, remoção e compensação no servidor. Uma transferência futura de cavalo deve resolver seus equipamentos antes de mudar o proprietário. |
| Haras | Modelar armazenamento e transferências como casos de uso futuros. A capacidade atual pertence à bolsa do jogador. |
| Interfaces | Expor projeções autorizadas a um `Player.UserId` vindo do servidor. Manter concessão de itens, restauração e troca de inventários restritas a código servidor. |
| Persistência | Guardar snapshots por proprietário e planejar salvamento, concorrência, migração e reentrada antes do DataStore. |

## Decisões verificadas

- A mesma instância tem uma única localização. Os testes cobrem repetição de equipar, IDs duplicados no mesmo lote ou em inventários distintos e substituição com a bolsa cheia.
- A capacidade é validada antes da gravação. Os testes cobrem adições que só caberiam em parte, divisões sem espaço e nova tentativa de desequipar após liberar espaço.
- A restauração é preparada em memória e publicada após a validação completa. Os testes cobrem restauração rejeitada por slot ou ID duplicado, excesso de capacidade, propriedade e dados inválidos, seguida de restauração válida.
- O catálogo admite tipos duráveis e chaves de integração, mantendo desgaste, efeitos e balanceamento de cuidados para etapas futuras.
