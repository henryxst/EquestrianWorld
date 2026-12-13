# Fase 23.1 · Hotfix P0 da pré-inspeção do terreno

## Causa confirmada na sessão do usuário

Às 21:23:38, o Studio registrou `invalid argument #1 to 'ipairs' (table expected, got Vector3)` em `ValeService.terrain`, chamado por `build`, `PlayerLifecycle.start` e `Bootstrap`. A linha defeituosa percorria todos os valores do dicionário retornado por `Terrain:ReadVoxelChannels` e entregava cada valor a `ipairs(channel)`. Um desses valores era um `Vector3`. A pilha identifica o tipo, e o código identifica a expressão, mas o nome da chave não consta da pilha. O teste representa esse metadado com a chave `Size`. `Region3.Size` é usado separadamente como vetor para calcular o canto inferior da região. `ReadVoxels` não é usado pelo projeto.

Trecho anterior:

```luau
local channels = terrain:ReadVoxelChannels(region, cell, {"SolidOccupancy", "LiquidOccupancy"})
for _, channel in pairs(channels) do
    for _, column in ipairs(channel) do
        -- verifica as ocupações
    end
end
```

Trecho corrigido:

```luau
local channels = terrain:ReadVoxelChannels(region, cell, {"SolidOccupancy", "LiquidOccupancy"})
VoxelChannels.assertUnoccupied(channels, 8, height / cell, 8)
```

O validador lê explicitamente `SolidOccupancy` e `LiquidOccupancy`, os dois canais solicitados segundo o contrato da API. Valida a forma XYZ e as ocupações numéricas esperadas. Bloqueia sólidos ou água preexistentes e rejeita um canal ausente ou malformado. A pré-inspeção de todas as regiões continua antes da primeira escrita. A geração de sólidos e água corrigida no incremento anterior permanece ativa. [Contrato de ReadVoxelChannels](https://create.roblox.com/docs/reference/engine/classes/Terrain#ReadVoxelChannels) · [Código](../src/shared/world/ValeVoxelChannels.luau)

## Auditoria de testes e adaptadores

A suíte anterior executava módulos puros. Seus testes de terreno montavam os buffers de escrita em Luau e verificavam números e matrizes. Nenhum mock de leitura simulava o retorno misto de `ReadVoxelChannels`. O adaptador que falhou no Studio era compilado e analisado, mas não executado pelo Luau CLI. A assinatura de ferramentas aceita um dicionário com valores amplos e por isso a análise estática não rejeitou o loop que percorre todos os valores. A compilação e os builds Rojo verificam estrutura e tipos, mas não executam chamadas da engine.

A nova regressão usa um vetor nativo do Luau, como metadado do retorno, e demonstra que o loop anterior falha. O mesmo retorno é aceito pelo validador usado pelo servidor. Outras duas regressões protegem terreno sólido e água preexistentes e exercitam canal ausente e truncado. O vetor do CLI representa o comportamento relevante de iteração, enquanto o teste físico continua usando `Vector3`, `Region3` e `Terrain` reais. [Testes](../tests/Phase17Vale.test.luau)

A auditoria estática rastreou a composição de terrenos, construções, NPCs, cavalos e spawn, a admissão do perfil em memória e o registro dos quatro remotes. Nos consumidores de contratos análogos, `GetBoundingBox` é tratado como par de `CFrame` e dimensões. Os consumidores de `Raycast` verificam ausência antes de usar o resultado, ou só comparam a ausência. `GetPartBoundsInBox` é tratado como lista de partes. `Vector3` e `CFrame` são usados com operações geométricas, `Enum.Material` fica no adaptador de terreno, e os adaptadores Roblox mantêm cliente, servidor e persistência em seus contextos. A auditoria não encontrou outro iterador sobre dicionário de canais nesse fluxo. Isso não substitui Play.

## Sistema automotivo

O log fornecido atribui o erro de publicação para DataStore a `CarSystem.leaderstats`, linha 2, no sistema `cloud_8517667910.Limited Car System`. As demais pilhas automotivas apontam a A-Chassis e aos scripts de câmera e som desse componente. A inspeção da V2 anterior, da V2 revista e do código do jogo não encontrou esse componente. Atribuí-lo a um plugin específico, pacote ou importação exige o arquivo da sessão que falhou ou uma comparação controlada. Nenhum componente externo foi executado ou removido nesta revisão.

Para isolar a origem, feche Play, desative temporariamente plugins de terceiros em **Plugins → Manage Plugins**, abra a nova V2 diretamente do disco e repita Play. Se encontrar o componente no Explorer antes de Play, preserve o arquivo local em uma cópia e envie essa cópia para inspeção. Se surgir apenas durante Play, registre as primeiras pilhas com plugins desativados. Mantenha o place local e a persistência em memória.

## Reteste físico da V2

1. Extraia o ZIP da revisão 23.1 em outra pasta. Abra `EquestrianWorld-PrimeiroTeste-V2.rbxlx` com **File → Open from File**. Deixe desligadas as flags de persistência, viagem, mostra, mercado e captura. Abra **Output** e pressione **F5**.
2. Confira **Jogar**, spawn, terreno, cenário e caminhada. Abra **Haras**, **Território**, **Mapa do Universo** e **Inventário**. O mapa do universo deve indicar a viagem indisponível em memória. Visite a vila e a área do haras, identifique NPCs, monte com **E**, mova-se e desmonte com **X**.
3. O ZIP inclui `Studio-Smoke-Servidor.luau` para colar opcionalmente na **Command Bar** no contexto **Server**, durante Play com um cliente. Ele lê uma célula fora do mapa, registra nomes e tipos das chaves reais de `ReadVoxelChannels` e verifica cenário, remotes, admissão e posição do personagem. Nenhum voxel é escrito pelo roteiro.
4. A partir de **Test → Server & Clients**, repita com dois clientes para verificar isolamento de perfil, reservas de montaria, respawn e reconexão. Se houver falha, registre a primeira pilha completa, o modo **Server** ou **Client** e o SHA do arquivo usado.

A aprovação física permanece em aberto. Esta revisão identifica e corrige a falha reproduzida pela pilha do usuário. Jogar, spawn, painéis, câmera e montaria do novo build aguardam a confirmação na engine. O place anterior foi preservado em separado e nenhuma fase seguinte foi iniciada.
