# Fase 4 · Trote, canter e galope na pista

O teste usa o mesmo `horse.glb`, rig e assento. O arquivo original contém somente `Horse_walk`. Trote, canter e galope são prévias criadas no projeto, usando os movimentos do passo em fases diferentes para cada membro e variando duração e apoio. O trote associa pares diagonais. Canter e galope usam liderança direita e sequências de fases distintas. Os contatos de referência foram estimados pela altura dos quatro ossos da ponta dos cascos no Blender. A fidelidade biomecânica, a aderência dos cascos e a naturalidade ainda precisam de revisão visual. Sem upload ou IDs Roblox.

O servidor autoriza o ocupante e mede a distância horizontal percorrida por quadro. A velocidade, inclusive a parada na borda, determina a combinação contínua de dois andamentos vizinhos. A ré permanece abaixo da velocidade de passo. As teclas 1–4 ajustam somente o limite de velocidade. O cavalo ainda precisa acelerar ou frear até o novo limite.

## Testar

1. Abra `EquestrianWorld-Fase4-Andamentos.rbxlx`. Copie `CavaloModelo` da Fase 3 para **ServerStorage → Modelos**. Para importar outra vez, use `Modelo/horse.glb`, deixe **Upload to Roblox** desmarcado e rode `Guardar-Cavalo.lua` com o modelo selecionado.
2. Em **F5**, monte com **E** e segure **W**. Use **1** para passo (5), **2** para trote (10), **3** para canter (16) e **4** para galope (22), em studs/s. Mantenha W e troque de 4 para 2 para observar a desaceleração. Solte W para voltar ao idle. **A/D** giram, **S** recua e **X** desmonta.
3. Para percorrer a reta toda, comece em uma ponta da pista e ande para a outra. Na borda o cavalo deve desacelerar visualmente para o idle pela ausência de deslocamento. Compare o tempo dos apoios e olhe o **Output** do servidor e do cliente. A Fase 4 fica em espera até sua confirmação.

## Verificação remota

Teste puro de seleção de velocidade, aceleração, desaceleração e fases dos quatro membros aprovado. Compilação Luau, LSP Roblox e build Rojo da pista aprovados. Os dados particulares do passo ficam no pacote privado. O Play real ainda está pendente.
