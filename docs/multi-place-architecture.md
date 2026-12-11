# Arquitetura multi-place, catálogo, progresso e viagens

## Entrada e catálogo

`projects/` contém sete projetos Rojo independentes. Cada projeto inclui `src/shared`, `src/server` e `src/client` e define um único identificador em `ServerStorage.EquestrianWorldId`. O bootstrap materializa só o cenário desse mapa. O piloto legado continua com `default.project.json`. O catálogo Luau descreve tipo, capacidade, região, seed, versão, coordenadas, serviços, atividades, clima e orçamento. [Catálogo de mapas](../src/shared/universe/WorldCatalog.luau) · [Montagem de cenários](../src/server/universe/PlaceSceneService.luau)

| ID | Função nesta fase |
| --- | --- |
| `WORLD_HOME` | Vale Central, propriedades de jogadores, infraestrutura de estoque e transporte |
| `WORLD_MARKET` | Centro Comercial aberto 24 h, estação, alimentos, equipamentos, cavalos, catálogo de materiais, imobiliária e farmácia |
| `WORLD_COMPETITION` | Contratos de provas, inscrições, arenas e calendário |
| `WORLD_BREEDING` | Contratos de genética, exames e cruzamento |
| `WORLD_WILD` | Contratos de exploração e captura, com captura fechada |
| `WORLD_TRAINING` | Contratos de pista e atividades especializadas |
| `WORLD_EXHIBITION` | Contratos de exposições, eventos e leilões, sem operações bilaterais novas |

O ciclo global de 60 minutos usa a mesma época e hora de servidor em ambos os mapas. O clima usa buckets determinísticos de seis minutos com seed e perfil regional. Reprodução, cuidados e crescimento continuam no domínio existente e processam o tempo decorrido ao recuperar o perfil. O Centro Comercial usa três janelas de turno (06–14, 14–22 e 22–06). A projeção de turno é independente de preço, saldo e estoque. A troca física de funcionários fica para a fase correspondente.

## Persistência, lease e limites de concorrência

Home e Market usam o mesmo registro versionado `world_v1` quando o modo multi-place de teste é ativado. O adaptador usa o DataStore `Equestrian_Test_<GameId>` no escopo `stage18_universe`. A economia, os perfis, o inventário, a genética e o plantel continuam no driver anterior. O snapshot recebe uma seção opcional `universe` v1 com território e bilhetes. Ausência da seção significa estado territorial e viagens ainda vazios. Os snapshots de teste por PlaceId da Fase 17 permanecem isolados.

Cada região tem identidade persistente própria. `PlaceId` é configuração da Experience. `JobId` identifica apenas a sessão executora. O agregado mantém **um gravador para todos os mapas e regiões do piloto**. O lease de 120 s e o fencing já existentes protegem a aquisição, renovação, liberação e rejeição de gravações atrasadas. Uma compra de terreno e o débito passam pela mesma mutação do agregado. O recibo e a revisão da solicitação evitam reaplicação. O adaptador grava o snapshot por `UpdateAsync`. Outros mapas aguardam o escritor. `MemoryStoreService` foi consultado e não é necessário para a coordenação serializada atual. [Fencing e salvamento](../src/server/persistence/WorldSession.luau) · [Referência Roblox de UpdateAsync](https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore#UpdateAsync) · [MemoryStoreService](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreService)

A maior limitação é que **Home e Market não têm autoridade durável simultânea**. O piloto permite vários jogadores compartilharem a região em um job. O handoff de viagem exige que o viajante seja o único jogador conectado na origem. Um job novo aguarda se o escritor estiver ocupado e apresenta indisponibilidade. Nenhum lote substituto é atribuído ao proprietário. O orçamento anterior de 512 recibos por perfil continua valendo. Escala multi-job simultânea requer partir as autoridades de contas, cavalos e território com reconciliação durável. Esse corte precisa de desenho e testes próprios.

## Viagens e recuperação

1. O servidor valida o jogador, a estação, a montaria desmontada, o registro de destino, a configuração dos Places e a presença exclusiva na origem.
2. A seleção pode ser vazia, usar o cavalo ativo ou combinar o ativo com outro cavalo escolhido na ficha. O servidor confirma propriedade, localização, saúde, cuidados e ausência de sessão de treinamento. A fase limita a dois cavalos e não cobra transporte.
3. O driver grava um bilhete de quatro minutos e bloqueia novas ações daquele perfil. A origem salva o agregado e encerra a autoridade antes de despachar.
4. O adaptador usa `TeleportService:TeleportAsync` com `TeleportOptions.ReservedServerId` igual ao GUID emitido pelo servidor. Esse GUID é o identificador de reserva recomendado pela referência atual. Ele não é um código de acesso. Apenas a referência ao bilhete é transportada nos metadados.
5. A próxima sessão valida o mapa permitido durante transferência. O recebimento confere o jogador Roblox, mapa, origem e identidade da Experience, bilhete persistente e validade. Uma única aplicação muda o local lógico do usuário e dos cavalos selecionados. Os demais cavalos ficam na origem. A admissão do cliente espera a gravação do recebimento.
6. A origem pode repetir um `TeleportInitFailed` uma vez. Se o jogador desconectar ou o destino falhar sem recebimento, o estado antigo permanece. Depois da expiração, um **novo job da origem** pode cancelar o bilhete e recuperar o perfil. O servidor que já encerrou sua autoridade não reinicia operações. Reenvios confirmados são idempotentes. Um job da origem que ainda estiver aberto não assume o patrimônio após entregar a autoridade.

[Contrato de bilhetes](../src/shared/universe/TravelState.luau) · [Adaptador Roblox](../src/server/universe/WorldTransferService.luau) · [Teleportando entre Places](https://create.roblox.com/docs/projects/teleport) · [TeleportOptions.ReservedServerId](https://create.roblox.com/docs/reference/engine/classes/TeleportOptions#ReservedServerId)

## Habilitação de teste

Use somente uma Experience isolada cuja publicação tenha sido autorizada. Configure `EquestrianMultiPlaceTest=true` e `EquestrianPlace_WORLD_HOME` e `EquestrianPlace_WORLD_MARKET` com os PlaceIds reais dessa Experience. Outros IDs são opcionais no catálogo e continuam bloqueados. O adaptador aceita somente Studio no ambiente real de teste ou servidor reservado dessa Experience. O servidor público padrão recusa esse modo. O ambiente precisa conceder acesso de teste aos DataStores. Não informe PlaceIds fictícios. TeleportService real requer ensaio em cliente Roblox publicado para teste. Os artefatos locais não fazem viagens reais entre sessões independentes.
