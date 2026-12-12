# Sinalizadores da Fase 20

O servidor resolve os sinalizadores uma vez, no bootstrap. Todos iniciam fechados. Os dois pilotos dependem de execução no Studio com memória, do Place correto e de atributo no DataModel definido antes do Play. O gateway tem lista explícita de ações por piloto.

| Controle | Estado padrão | Critério de ampliação |
| --- | --- | --- |
| `EquestrianLocalShow` | Fechado. Permite inscrição e retirada apenas em `WORLD_COMPETITION`. Julgamento e resultado são internos, com taxa e prêmio zero | Testar dois clientes, abandono, desconexão e reentrada no Studio |
| `EquestrianLocalHorseMarket` | Fechado. Permite anunciar, comprar e retirar anúncio em `WORLD_MARKET`, junto ao balcão | Verificar corrida de compra, saldo, capacidade, titularidade, recuperação e persistência distribuída |
| Captura espacial | Fechada na Reserva. A chave legada de QA permanece restrita ao piloto anterior em memória | Validar distância, visibilidade, colisão, reserva e captura concorrente no Studio |
| Comércio bilateral de itens e trocas diretas | Fechados nos remotes | Provar isolamento de recursos e liquidação idempotente em sessões diferentes |
| Leilões | Fechados nos remotes | [Custódia, liquidação e recuperação](auction-system.md) |
| Premiações | Fechadas para o piloto e para os remotes | Reconciliação de recibos e testes após perda de autoridade, além de aprovação do balanceamento |
| Serviços entre jogadores e reprodução comercial | Fechados | Validar permissões, reserva, cobrança, idempotência e recuperação |
| Julgamento biomecânico | Fechado | Assets, contatos dos cascos, medição na engine e revisão quadro a quadro |

[Modelo de persistência e segurança](persistencia-seguranca.md) · [Verificação física proposta](fase20-equestrian-career.md#revisão-no-studio)
