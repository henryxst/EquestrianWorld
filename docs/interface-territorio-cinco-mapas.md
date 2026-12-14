# Interface, terrenos e cinco mapas

A atualização preserva a correção do terreno da Fase 23.1. A interface usa tons de grafite, areia e bronze, com hierarquia tipográfica, ações identificadas por texto e navegação compacta em telas menores. As referências Wild Horse Islands e LCS:EQuest orientam o uso de grades, ficha equina e ajustes de imagem. O projeto mantém seus próprios painéis e ativos.

## Teste local

Abra `home.rbxlx` no Studio e pressione F5. Use **Jogar**, abra a **Mochila** pelo HUD e consulte **Plantel**, **Mapa do universo** e **Território**. As coleções no desktop apresentam os detalhes ao lado da grade. Em telas compactas, os detalhes aparecem abaixo. **Configurações → Imagem** contém saturação, contraste, brilho, intensidade solar e suavidade simulada por luz ambiente. Os ajustes são locais à sessão. O catálogo de sons continua desligado.

No Vale, escolha um terreno no mapa e vá até seus limites para comprar. O servidor valida distância, propriedade e saldo. Um terreno próprio oferece acesso à construção e ao painel **Instalações e melhorias**, que reutiliza a progressão do Haras. Os lotes vizinhos elegíveis podem ser incorporados. As ações conservam saldo, recibo e autorização no servidor. Em outras localidades a imobiliária pode exibir os terrenos. A compra física fica no Vale.

## Conexões

O painel exibe cinco destinos conectáveis e indica o estado de embarque. Abra cada build no Studio para conferir o mapa individualmente.

| Mapa | Build | Atributo do PlaceId |
| --- | --- | --- |
| Vale dos Marchadores | `home.rbxlx` | `EquestrianPlace_WORLD_HOME` |
| Centro Comercial | `market.rbxlx` | `EquestrianPlace_WORLD_MARKET` |
| Reserva Selvagem | `wild.rbxlx` | `EquestrianPlace_WORLD_WILD` |
| Centro de Treinamento | `training.rbxlx` | `EquestrianPlace_WORLD_TRAINING` |
| Centro de Reprodução | `breeding.rbxlx` | `EquestrianPlace_WORLD_BREEDING` |

Competições e Exposições mantêm seus builds de revisão fora dessa rede. Para testar viagem real, use uma única Experience isolada com cinco PlaceIds distintos e autorizados. Em cada Place, configure os cinco atributos numéricos e `EquestrianMultiPlaceTest=true` no DataModel. O fluxo usa bilhete validado no servidor, armazenamento de teste e servidores reservados. A estação valida o jogador e a proximidade. A implementação atual usa o agregado de teste com um único gravador e exige um jogador no servidor de embarque. Nenhum PlaceId vem da interface ou do ZIP.

O Studio pode abrir e verificar os cinco cenários em memória. O embarque real precisa do cliente Roblox conectado à Experience de teste autorizada. Compare chegada, retorno, saldo, plantel e lotes. Repita com falha de embarque e reconexão. [Configuração de persistência](multi-place-architecture.md#habilitação-de-teste) · [TeleportOptions](https://create.roblox.com/docs/reference/engine/classes/TeleportOptions)

## Build reproduzível

Com Rojo e Python no PATH, execute `py -3 scripts/build-places.py`. O script gera também os builds de revisão. Execute `py -3 scripts/verify.py` para reproduzir as suítes. Layout, controles, persistência e teletransporte real ainda exigem ensaio físico.
