# Fase 3 · Idle e Horse_walk na pista

A pista continua usando o `horse.glb` do usuário, sem alterar malha, texturas, ossos ou assento. O GLB contém `Horse_walk` e não contém idle. O ensaio acrescenta um idle local com leve movimento de cabeça, pescoço e orelhas. O exportador preserva o passo original em 55 amostras por osso, para os 38 ossos, em 1,792 segundo. A translação de root fica a cargo do controlador da pista. Virar parado e chegar ao limite da pista retornam ao idle.

Cada cliente aplica offsets de `Bone.Transform` aos ossos importados. O servidor continua controlando assento e movimento e replica somente o estado de deslocamento desta prévia. A troca visual usa até 0,16 segundo de interpolação. Esta revisão é uma prévia local, sem `AnimationId` e sem publicação de clipes. A integração futura por `AnimationController` e `Animator` fica para validação posterior. O GLB particular e o lote de dados produzido pelo exportador ficam no pacote privado, fora do Git.

## Teste no Studio

1. Abra **EquestrianWorld-Fase3-Animacoes.rbxlx**. Fora do Play, importe **Modelo/horse.glb** por **File → Import 3D**, com **Upload to Roblox** desmarcado. Se já importou esse mesmo cavalo na Fase 2, pode copiar o modelo de `ServerStorage > Modelos` para a pasta com o mesmo nome na nova pista.
2. Se importou agora, selecione o modelo no Explorer e cole **Guardar-Cavalo.lua** na Command Bar. Confira `ServerStorage > Modelos > CavaloModelo`.
3. Pressione **F5** e aguarde o cavalo. Observe a cabeça e as orelhas quando ele estiver parado. Pressione **E** para montar. Segure **W** para ver o passo, solte **W** para voltar ao idle e use **A/D** para girar. **S** testa marcha à ré usando o ciclo em sentido inverso. **X** desmonta.
4. Confira **Output → Client**. A mensagem `[Horse] Idle e Horse_walk ativos` indica que o cliente encontrou dados e ossos. Observe transições, cascos e altura da sela. No teste de dois clientes, veja se ambos enxergam a troca. O alinhamento de poses, o Play físico e a replicação visual ainda aguardam confirmação no Studio.

## Reproduzir o pacote privado

```powershell
New-Item -ItemType Directory -Force build | Out-Null
rojo build projects/montaria-teste.project.json -o build/Pista-base.rbxlx
py -3 qa/montaria/exportar_passo.py "C:\caminho\horse.glb" build/Pista-base.rbxlx build/EquestrianWorld-Fase3-Animacoes.rbxlx
```

O exportador aceita o arquivo original conferido por SHA-256. A auditoria verificou o nome do clipe, as 55 amostras por osso, a duração, a normalização das rotações e a continuidade do ciclo. A compilação Luau, o Luau LSP e o build Rojo verificam código e estrutura, sem executar animações na engine.
