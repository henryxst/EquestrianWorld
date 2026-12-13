# Hotfix P0 · Entrada no Roblox Studio

## Diagnóstico confirmado no código e nos arquivos

1. A V1 chamou `WriteVoxelChannels` com as listas de `LiquidOccupancy` vazias e colocou ocupação líquida em `SolidOccupancy`. O código também usava `Enum.Material.Water` em `SolidMaterial`. A API exige três dimensões preenchidas e reserva o canal líquido para água. Essa chamada ocorria dentro da geração do cenário, antes de o servidor publicar `ReplicatedStorage.EquestrianTransport`. O defeito explica uma falha de inicialização e é compatível com a mensagem de conversão de `nil` relatada. A associação dessa linha à mensagem da sessão do usuário continua pendente da pilha do Output e de um novo Play. [Roblox Terrain](https://create.roblox.com/docs/reference/engine/classes/Terrain#WriteVoxelChannels)
2. A V1 foi gerada pelo projeto padrão, que não inclui `ServerStorage.EquestrianWorldId`. Nesse contexto a aplicação não instala os serviços de Território e Mapa do Universo. A V2 usa `projects/home.project.json`, que declara `WORLD_HOME`, com o mesmo gerador do Vale e as projeções desses painéis.
3. As buscas no código rastreado e na cópia original do RBXLX não encontraram `Limited Car System`, `cloud_8517667910`, `LimitedCars`, `Ferrari`, `Dealership`, `A-Chassis Tune` ou `A-Chassis Interface`. Os nomes dos erros e a hierarquia fornecida associam-nos ao componente automotivo na sessão relatada, mas a origem exata permanece aberta. As hipóteses incluem modelo, pacote inserido ou plugin. O arquivo modificado no computador do usuário e o log com as pilhas não estavam disponíveis. Nenhum script externo foi executado, removido ou classificado. A V2 foi produzida do Git em uma cópia separada. A V1 original foi preservada.
4. Nas duas cópias auditadas, `DataStoreAdapter`, um ModuleScript de `ServerScriptService`, é o único módulo com `DataStoreService`, `GetDataStore` e `UpdateAsync`. Ele também consulta orçamento de requisições. Não foram encontradas chamadas a `GetOrderedDataStore`, `GetAsync`, `SetAsync` ou `RemoveAsync` no código do projeto. `PlayerLifecycle` usa o adaptador somente com flags de persistência explicitamente ativadas e valida as condições dos Places de teste. Na V2 ele é carregado sob demanda e exige contexto de servidor. A sessão local usa `MemoryStorage` no servidor e solicitações passam por `TransportProtocol` e `RemoteGateway`. A origem exata do erro de DataStore no cliente depende da pilha da sessão que o emitiu.
5. A busca estática pelos scripts e pelo XML não encontrou `require` numérico direto, `InsertService`, `AssetService`, `LoadAsset`, `GetObjects` ou chamadas HTTP externas. Os usos de `HttpService` no código são para `GenerateGUID`. Não há evidência para atribuir o aviso de densidade ao place original. Ele não configura `PhysicalProperties` ou densidade física zero.

## Correções e observabilidade

- `ValeService` e `ValeVoxelChannels` montam canais completos e separam sólido, ocupação e água. O mapa, suas construções e coordenadas foram preservados.
- `Bootstrap.server` registra o erro de inicialização com traceback no Output do servidor e sinaliza a falha ao cliente. `WorldSession`, `InterfaceService` e `ServiceContainer` preservam a causa de falha de perfil ou projeção no Output do Studio, com log limitado por rota e sem enviar o detalhe ao cliente.
- `RemoteAdapter`, `InterfaceController` e `InterfaceApp` aguardam a replicação dos remotes, diferenciam falha do servidor de conexão genérica e liberam **Jogar** após a leitura autorizada do perfil.
- `PlayerLifecycle` e `DataStoreAdapter` isolam a inicialização de armazenamento durável do modo local. Os remotes `Request`, `Reply`, `Update` e `Ride` continuam associados ao servidor. O cliente não conecta diretamente à persistência.

## Verificação e reprodução

Foram executados 410 testes em 18 suítes, incluindo duas regressões do buffer de voxels e um teste do protocolo e gateway com sessão real de domínio em memória antes e depois da admissão. Passaram sete simuladores, Luau Analyze, compilação, Luau Language Server com tipos Roblox, build e sourcemap padrão, os sete projetos independentes, links relativos e diff. O teste do gateway usa uma projeção de teste e não substitui a execução dos painéis na engine. A inspeção XML conferiu o marcador `WORLD_HOME`, a ausência dos nomes automotivos e a localização da única dependência de DataStore.

```powershell
New-Item -ItemType Directory -Force build | Out-Null
rojo build projects/home.project.json -o build/EquestrianWorld-PrimeiroTeste-V2.rbxlx
py -3 scripts/verify.py
```

## Reteste físico pendente

Abra **EquestrianWorld-PrimeiroTeste-V2.rbxlx** por **File → Open from File** em uma sessão nova do Studio. Para isolar possíveis injeções, desative temporariamente plugins de terceiros em **Manage Plugins**. Mantenha as flags de DataStore e de viagem desligadas. Use **Play (F5)**, abra Explorer e Output e confira `Workspace.ValeDosMarchadores.Ready`, `EquestrianBootState` em ReplicatedStorage e `EquestrianTransport`. Depois confirme **Jogar**, spawn e câmera, percorra um trecho a pé e montado, abra **Haras**, **Território** e **Mapa do Universo**. O painel do Universo deve abrir e indicar viagens indisponíveis em memória. Pare a sessão e repita com dois clientes para verificar admissão e isolamento. Preserve a V1 e qualquer versão salva localmente.

Se o sistema automotivo aparecer outra vez, registre se ele aparece no Explorer antes ou depois do Play. Salve uma cópia separada do projeto para inspeção e exporte as primeiras pilhas completas, mantendo os indicadores **Server/Client**. O primeiro teste físico da V2 continua pendente. Nenhum dado de produção foi acessado.
