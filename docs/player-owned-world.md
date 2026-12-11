# Região, catálogo territorial, propriedades e construção

## Vale Central

`vale_central` é a região persistente do piloto. Conserva a seed da Fase 17 e seis parcelas de contornos chanfrados. A área territorial e a área edificável são distintas. Elas compartilham o vale, sem instanciar um haras por jogador. Os limites e o corredor central mantêm estrada, mata, margem e vizinhos acessíveis. As parcelas contíguas da mesma coluna são elegíveis à expansão. O catálogo inclui preço piloto, terreno, referência de água, coordenadas e limites. A meta configurável 70%/20%/7%/3% orienta a expansão. O piloto de 384 studs preserva o traçado e ainda não implementa essa proporção. 1.024, 2.048 e 4.096 studs continuam desativados. [Catálogo territorial](../src/shared/universe/TerritoryPlan.luau)

## Mercado e permissões

A imobiliária projeta o catálogo regional, as áreas e a disponibilidade. Para comprar, o jogador precisa estar fisicamente perto da parcela no Vale, com perfil carregado e saldo suficiente. O preço vem do catálogo do servidor. O agregado aplica o débito e registra o proprietário em uma única revisão. Um lote ocupado é recusado antes de cobrar. O mesmo domínio confirma uma expansão só quando existe lote contíguo do mesmo dono.

O dono concede a outros jogadores os papéis visitante e editor. Somente dono e editor podem operar peças. Visitante autorizado pode usar portas privadas. Caminhos e acessos públicos continuam compartilhados. Não há transferência bilateral de escrituras ou cobrança real. [Domínio de propriedade](../src/shared/universe/TerritoryState.luau) · [Montagem e interações](../src/server/universe/EstateSceneService.luau)

## Cadastro de construções

O editor reaproveita catálogo, confirmação, gateway, revisão e recibos. Duas grades oferecem 2 e 0,5 studs de precisão. É possível girar em quartos de volta, escolher madeira, pedra ou tijolo, escolher cor, posicionar, mover e remover. O servidor valida catálogo, custos, permissões, tamanho do objeto, distância, forma chanfrada, sobreposição de peças, corredor central e volumes ocupados. A caixa da prévia verifica a área edificável. A confirmação do servidor também leva em conta a cena e o patrimônio.

| Família | Peças disponíveis |
| --- | --- |
| Residencial e armazenamento | Sede rural e galpão |
| Manejo e criação | Baia com porta, comedouro, bebedouro e área de manejo |
| Pastagem e cercamento | Cerca e porteira funcional |
| Infraestrutura e treino | Pisos, piso de treino e lampião |
| Decoração | Jardineira e banco |

A compra do terreno autoriza as construções espaciais. Comprar uma baia visual ou um galpão não concede automaticamente capacidade zootécnica ou slots extras de depósito. O domínio de instalações segue disponível no Haras e permanece a fonte de estoque, capacidade e alocação de cavalos. A união entre cada unidade construída e sua função persistente individual precisa de validação e desenho adicional.

## Persistência regional

O snapshot armazena `RegionId`, `PlotId`, dono, recibo, permissões, IDs de catálogo, posições, rotação, material e cor. A topografia e os limites vêm da versão territorial. Estoque, capacidade, dados dos cavalos e melhorias lógicas continuam nas respectivas seções do agregado. Modelos e luzes são reconstruídos a partir do snapshot quando o escritor carrega a região. A desconexão do proprietário não remove as peças do job. Em memória, encerrar o job reinicia os dados. A restauração entre jobs é do modo durável de teste.

A fase preserva a leitura de snapshots anteriores, limita 24 peças por parcela e 12 papéis delegados por propriedade. A serialização mantém o limite de bytes do agregado anterior. Salvamento incremental por chave e armazenamento de funcionários dependem de esquema posterior. [Arquitetura e autoridade](multi-place-architecture.md#persistência-lease-e-limites-de-concorrência)
