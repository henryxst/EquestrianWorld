# Fase 2 · Assento e montaria do Horse

A pista local usa o GLB particular nomeado `ServerStorage > Modelos > CavaloModelo`. O ensaio está separado do Vale. Não usa DataStore, catálogo de animações, captura ou serviços de produção. O GLB enviado pelo usuário fica no pacote de teste privado, fora do Git.

O servidor clona o modelo para a pista. Os ossos `spine.006` e `spine.007` posicionam o assento na região da sela. A direção vem da cabeça (`scull`) em relação ao dorso. O teste ajusta a altura da cópia para 6,5 studs e mantém a malha e rig originais no ServerStorage. O assento é invisível e usa a ocupação nativa do Roblox. A pista está vazia, com piso plano. O protótipo limita o deslocamento dentro dela.

O prompt exige proximidade e reserva um jogador por vez. O cliente envia somente aceleração e direção discretas. O servidor exige que o remetente seja o ocupante, limita a frequência e interrompe o movimento se deixar de receber comandos. O comando de desmontagem tenta uma área lateral livre. A escala e a posição final do assento pedem inspeção visual no Studio. O cavalo anda de forma cinemática nesta fase e não reproduz o clipe do GLB.

## Teste no Studio

1. Abra `EquestrianWorld-Fase2-Montaria.rbxlx`.
2. Fora do Play, importe `Modelo/horse.glb` usando **File → Import 3D**. Deixe **Add to Workspace** ativo e **Upload to Roblox** desativado. Selecione somente o Model importado e cole `Guardar-Cavalo.lua` na **Command Bar**. Confira `ServerStorage > Modelos > CavaloModelo` antes de salvar localmente.
3. Pressione **F5**, abra **Output** e caminhe até o cavalo. **E** monta, **W/S** avança ou recua, **A/D** gira, **X** desmonta. Solte as teclas para parar. Repita desmontagem e remontagem. Se você já tem o cavalo importado com o rig completo, poderá copiar o modelo para a pasta Modelos do novo place antes do Play.
4. Confira o alinhamento do cavaleiro, se ele acompanha o cavalo em movimento, se a desmontagem lateral é segura e se o Output não tem erros em **Server** e **Client**. Depois use **Test → Server & Clients** com dois clientes. O segundo jogador deve receber a montaria somente depois que o primeiro a liberar. Teste a saída do primeiro cliente montado.

## Build e verificação

```powershell
rojo build projects/montaria-teste.project.json -o build/EquestrianWorld-Fase2-Montaria.rbxlx
```

A compilação e a análise Luau/LSP verificam os dois scripts com os tipos da engine. Play, ocupação do Seat, câmera e deslocamento com avatares reais requerem Roblox Studio.
