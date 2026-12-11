# Persistência, integração e segurança

## Composição e ambientes

O bootstrap servidor monta `PlayerLifecycle` e `ServiceContainer`. Os adaptadores existentes continuam fornecendo um único registro de cavalos, inventário, cuidados, genética e reprodução, treinamento, economia e propriedades. O contêiner instancia uma única exploração e uma única agenda de competições ligadas a esses serviços. `WorldSnapshots` coordena os snapshots. `WorldSession` controla o ciclo de vida e as escritas. O cliente usa `RemoteAdapter` com as projeções da Etapa 12. A demonstração permanece nos módulos e testes, fora do bootstrap de jogo.

| Ambiente | Armazenamento | Ativação |
| --- | --- | --- |
| Desenvolvimento padrão | Adaptador em memória, no processo do servidor. A interface mostra sessão temporária. | Padrão. Reiniciar o processo perde dados em memória. |
| Testes Luau | Adaptador em memória com orçamento e falhas injetáveis. | Suítes automatizadas. |
| DataStore isolado | `Equestrian_Test_<PlaceId>`, escopo `stage13`, chave `world_v1`. | Exige Roblox Studio, place de teste com ID e atributo `EquestrianPersistenceTest = true`. Nenhuma execução real nesta entrega. |
| Produção futura | Nenhum DataStore de produção configurado. | Depende de validação da engine e de revisão. O adaptador rejeita nomes fora do prefixo de teste. |

## Agregado e atomicidade

Uma chave guarda o **mundo piloto inteiro**, com perfis por `Player.UserId`, revisão do mundo, token de fencing e último recibo de escrita. Cada perfil contém criação, último acesso, revisão, preferências iniciais e os recibos das intenções processadas. Carteira, inventário, cavalos, estoque, genética, saúde, progresso, propriedades e histórico continuam nos snapshots de domínio, sem uma segunda cópia no perfil. Preferências do painel ainda mudam apenas no cliente. O esquema já reserva seus valores iniciais.

O agregado contém registro global de cavalos, economia e seu journal, capturas e competições. A parte individual associa inventário, reprodução e propriedade ao jogador, e associa cuidados e treinamento ao ID persistente do cavalo. Na restauração a ordem é **registro → inventários → cuidados → reprodução → treinamento → economia → capturas → propriedades → competições**. A economia compara recibos e transferência de propriedade, as capturas restauram origens e reservas, e as competições verificam inscrições e prêmios. Os GUIDs do registro preservam identidade na venda, na captura e no nascimento. Nenhum cavalo é recriado ao restaurar um perfil.

Uma confirmação de `UpdateAsync` publica dinheiro, inventário, propriedade, genética, capturas, resultados e recibos juntos naquela chave. A lógica nunca depende de um `GetAsync` seguido de `SetAsync`. As transformações toleram reexecução e não chamam o domínio. O adaptador usa somente a resposta confirmada do armazenamento. Nenhuma garantia de atomicidade abrange duas chaves, dois mundos ou outro serviço. O limite conservador é de 2,7 MB estimados para JSON, com rejeição de estruturas inválidas. O desenho é intencionalmente pequeno e ainda precisa de uma estratégia de fragmentação antes de escalar.

**Um servidor por agregado pode gravar e receber jogadores em modo de jogo.** Dois jogadores podem jogar no servidor que detém a sessão, mas outro processo fica bloqueado até a liberação ou expiração. Isso evita que dois registros globais contenham a mesma identidade ou carteira. A troca de servidor pode exigir aguardar a liberação. Os mercados e rankings não formam um registro global de produção. MemoryStore e MessagingService foram avaliados e ficaram fora do piloto: um armazenamento temporário ou uma notificação não substituem o registro durável.

## Ciclo de vida e recuperação

- Estados explícitos do mundo e das sessões locais distinguem não carregado, carregando, disponível, salvando, bloqueado, falha, encerrando e encerrado. `PlayerAdded` e os jogadores já presentes aguardam a disponibilidade. A carteira, o haras e os cavalos iniciais são concedidos quando a chave não contém aquele perfil e o domínio confirma ausência dos recursos.
- A sessão usa GUID, ID do servidor, prazo de **120 s** e fencing crescente. Renovação e escrita exigem o mesmo token, a mesma revisão de base e prazo ainda válido. Sessões obsoletas não gravam. Uma instância que perde a sessão não reutiliza os serviços carregados para uma nova aquisição.
- Autosave configurable em **35 s** no piloto. Alterações se acumulam no agregado. Mesmo limpo, o processo precisa renovar a sessão. Há até quatro tentativas por operação, consulta ao orçamento de `UpdateAsync`, espera exponencial até 2 s mais jitter, e log de resultado. Se houve resposta ambígua, a mesma imagem e o mesmo recibo de escrita são mantidos até confirmação ou expiração. Enquanto a gravação está ambígua a sessão suspende mutações.
- `PlayerRemoving` solicita salvamento. `BindToClose` impede novos remotes e tenta concluir a escrita e liberar a sessão. O laço tem janela de 12 s para novas tentativas, mas uma chamada individual pode demorar além dela. A engine controla o limite final. Perda abrupta recupera o último agregado confirmado e expira o bloqueio antigo.
- Esquema externo **v1**. A migração **v0 → v1** supre valores que não representam progresso: horário de acesso inicial igual à criação, revisão inicial, preferências padrão e recibos vazios quando ausentes. Snapshots internos mantêm suas próprias versões. Versão desconhecida, tipo incorreto, identidade incompatível, estrutura esparsa, NaN, infinito, ciclo ou dados fora do orçamento interrompem a carga. O servidor nunca grava um agregado vazio sobre um registro incompatível.
- Ganhos offline seguem os contratos existentes. O relógio servidor avança cuidados com o limite de simulação de HorseCare, e crescimento, gestação, pasto, manutenção e fases de eventos são calculados pelos serviços ao restaurar ou consultar. Treinamento exige sessão válida e tempo devido; nascimento exige gestação existente e devida. O genoma já sorteado e o ID do potro são preservados. Não há finalização automática de provas ou prêmios em segundo plano. Logs registram carga, migração, save, lock, falha de validação, rejeição e limitação de frequência sem payloads.

### Recuperação administrativa futura

1. Bloqueie entradas no mundo de teste durante o diagnóstico e registre o incidente, horário, ambiente, revisão e estado do bloqueio em registro reservado.
2. Preserve a versão problemática e uma versão anterior pelo mecanismo oficial de versões. Inspecione cópias em ambiente offline. Valide esquema, proprietários, IDs, recibos e relações de domínio no mesmo ordenamento de restauro. Um erro de leitura não autoriza concessão inicial.
3. Compare a última versão confirmada com recibos e registros de domínio. Correção deve ser revisada por outra pessoa. Se houver necessidade de recuperar versão histórica, isole um novo mundo de teste e importe a cópia validada com um token novo. Evite substituir a revisão ativa ou copiar saldos e cavalos separadamente.
4. Confirme reabertura, um primeiro autosave e uma nova reconexão. Registre as revisões e os resultados. A etapa não instala comando administrativo online de reescrita.

## Comunicação e modelo de ameaças

Os três `RemoteEvent` são criados pelo bootstrap em `ReplicatedStorage.EquestrianTransport`. **Request** recebe `{protocol=1,id,method,payload}`; **Reply** devolve a mesma correlação com estado e resposta segura; **Update** sinaliza mudança de disponibilidade ao cliente autorizado. O cliente usa retorno assíncrono com timeout de oito segundos. A camada avalia consultas e ações separadamente e entrega projeções paginadas, sem snapshots ou tokens do perfil. Consultas e intenções utilizam o esquema da Etapa 12. Uma revisão de perfil acompanha cada ação habilitada e o servidor exige a revisão corrente.

| Risco | Controle do piloto |
| --- | --- |
| Identidade falsa e acesso a outro plantel | No runtime a identidade vem do `Player` emitido pelo Roblox e é conferida com `Players`. A rota privada exige propriedade atual. Oferta bilateral pode ser consultada apenas pelas partes, conforme Economy. |
| Payload inválido e spam | Envelope sem campos desconhecidos, payload plano com até oito campos e 360 bytes de strings, IDs limitados e números finitos. Baldes por jogador e categoria: geral 20 e 6/s, leitura 12 e 4/s, interação 6 e 2/s, financeira 3 e 0,5/s. Estado descartado na saída. Logs de limite não incluem conteúdo recebido. |
| Saldo, preço, condição e tempo manipulados | Intenções transportam IDs, revisão e recibo, sem aceitar preço, dinheiro, quantidade, saúde, score, genética ou relógio. Loja resolve preço e uma unidade no servidor. Cuidado calcula sequência e aplica recursos com a regra existente. |
| Replay e corrida de operações | Revisão esperada, fila de escrita com bloqueio enquanto salva, ID de requisição e assinatura por jogador. Mesmo ID e assinatura retomam o resultado. Payload diferente com o mesmo ID é recusado. O piloto guarda até 512 recibos por perfil e recusa novas ações no limite; nunca apaga recibos ainda capazes de reaplicar ações. |
| Captura instantânea, nascimento repetido, prêmio artificial | Captura e inscrição competitiva não recebem ações de cliente neste piloto. O serviço só gera nascimento após gestação devida e reconcilia pelo ID. Histórico de competição e prêmios já confirmados entram no agregado. |
| Venda não autorizada e duplicação distribuída | Compra/venda de cavalos, aceitação de ofertas, cancelamento de anúncios e transações entre jogadores aparecem indisponíveis via remotes. Os mecanismos puros existentes permanecem preservados. O cenário de dois jogadores exercita a transação interna em um só agregado, sem transformar isso em autorização distribuída. |

### Interfaces conectadas

O menu e o HUD abrem a sessão real de serviços, seguidos por plantel, ficha, cuidados, inventário, equipamentos, loja, propriedades, genética, reprodução e treinamento. A lista de mercado mantém anúncios em consulta, sem fechar compra de cavalos. A agenda esportiva e o histórico são projeções do serviço quando existem dados cadastrados. Exploração mostra indisponibilidade por falta de validação espacial. Nenhuma projeção mistura os exemplos da demonstração com o perfil.

As ações habilitadas incluem alimentação e água em porção conhecida, higiene com ferramenta possuída, descanso, equipar, desequipar, compra e venda pessoal de itens suportados, estoque, construção, expansão, alocação, cobertura em instalação compatível, registro de nascimento e treino de chão com conclusão dependente do relógio. A interface distingue ação aceita em memória de gravação já confirmada. Em falha de entrega, a mesma requisição pode ser consultada sem reaplicar a operação.

## Checklist futuro no Roblox Studio

1. Use um place de teste isolado e previamente autorizado. Valide primeiro em memória e, com APIs do Studio habilitadas para esse ambiente, defina `EquestrianPersistenceTest` para testar DataStore separado. Verifique nome, escopo e ausência de dados de produção.
2. Abra um servidor com dois clientes. Confira carregamento, instância única de carteira e haras, cavalos distintos, HUD, inventário e validação de propriedade. Confira que inspeções privadas não chegam ao cliente errado.
3. Compre alimento, faça cuidados, equipe um item e inicie e conclua treino de chão. Teste intenção repetida, revisão antiga, saldo insuficiente, atraso e descarte de respostas. Teste toque, controle e navegação pela sessão.
4. Salve, desconecte e entre novamente, incluindo outro processo. Confirme que a concessão não se repete. Enquanto o primeiro servidor segura o mesmo mundo, confirme bloqueio do segundo. Teste a recuperação após liberação e após expiração.
5. Estimule falhas em ambiente isolado, teste retry e encerramento e compare com a última revisão confirmada. Verifique que estado incerto não inicia cópia paralela. Confira pedido de limitação de frequência e restauração de gestação, potro, histórico e recibos.
6. Verifique que comércio bilateral, captura física, prêmio solicitado por cliente e ações distribuídas permanecem indisponíveis. Registre os resultados de API, UI e recuperação separadamente. O teste Luau e o build não executaram a engine.

## Referências oficiais consultadas

Consulta em 11 de dezembro de 2026. O código usa operações condicionais de DataStore, ciclo de vida do jogador e três remotes assíncronos. RemoteFunction foi consultado para comparar o comportamento síncrono. [Data stores](https://create.roblox.com/docs/cloud-services/data-stores) · [GlobalDataStore](https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore) · [DataStoreService e orçamento](https://create.roblox.com/docs/reference/engine/classes/DataStoreService) · [Limites e erros](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits)

- Ciclo de vida e GUID. As páginas do Creator Hub de Players, DataModel e HttpService responderam com erro neste ambiente. A consulta foi feita pelo código-fonte oficial dos mesmos verbetes. [PlayerAdded e PlayerRemoving](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/Players.yaml) · [BindToClose](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/DataModel.yaml) · [GenerateGUID](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/HttpService.yaml)
- Remotes, fronteira cliente-servidor e serviços globais. [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) · [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction) · [Validação e segurança](https://create.roblox.com/docs/scripting/security/client-server-boundary) · [MemoryStore](https://create.roblox.com/docs/cloud-services/memory-stores) · [Mensagens entre servidores](https://create.roblox.com/docs/cloud-services/cross-server-messaging)
