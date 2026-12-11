# Abrir e testar o Vale no Roblox Studio

## Windows

Confirme Git, Rojo CLI 7.7.1 e Luau CLI 0.749. O Roblox Studio é necessário para o teste físico. Use o plugin Rojo apenas se desejar sincronizar arquivos durante a edição. [Git](https://git-scm.com/download/win) · [Rojo](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) · [Luau](https://github.com/luau-lang/luau/releases/tag/0.749) · [Roblox Studio](https://create.roblox.com/docs/studio/setup)

```powershell
Get-Command git, rojo, luau, luau-analyze, luau-compile
git clone https://github.com/henryxst/EquestrianWorld.git
Set-Location EquestrianWorld
git switch --track origin/dev/fase16-mundo-jogavel
New-Item -ItemType Directory -Force build | Out-Null
rojo build default.project.json -o build/EquestrianWorld-Vale.rbxl
if ($LASTEXITCODE -ne 0) { throw "Falha no build Rojo" }
rojo sourcemap default.project.json --output build/sourcemap.json
if ($LASTEXITCODE -ne 0) { throw "Falha no sourcemap Rojo" }
Get-ChildItem tests -Filter *.test.luau | Sort-Object Name | ForEach-Object {
    & luau $_.FullName
    if ($LASTEXITCODE -ne 0) { throw "Falha na suíte $($_.Name)" }
}
```

Para sincronizar, rode `rojo serve default.project.json` num terminal e conecte o plugin à porta exibida. Para rodar todos os verificadores com Python, execute `py -3 scripts/verify.py`. Acrescente `--lsp` e `--definitions` para análise Roblox, e `--blender` para o fixture FBX. [Guia da fundação](primeira-execucao.md) · [Verificador](../scripts/verify.py)

## Roteiro físico pendente

Abra o `EquestrianWorld-Vale.rbxl` em **File → Open from File**. Use **Play**. A região aparece durante a execução. Mantenha o padrão em memória até validar o fluxo. Registre o commit, o modo de teste e o Output de servidor e cliente ao registrar erros.

| Etapa | Ação | Critério |
| --- | --- | --- |
| Inicialização | Abra Explorer e Output. Aguarde `Workspace.ValeDosMarchadores.Ready` e `ReplicatedStorage.EquestrianTransport` | Servidor e cliente iniciados, sem exceções, spawn no haras. Abra Play novamente e compare o mesmo traçado |
| Menu e avatar | Clique **Jogar**, escolha um nome e uma aparência no painel do Vale, abra **Continuar** e Configurações | Aparência confirmada pelo servidor e aplicada novamente após respawn |
| Baias e montaria | Abra uma porta com E, aproxime-se do cavalo provisório e monte com E. Teste outra pessoa tentando montar o mesmo animal | Uma reserva por animal, porta livre antes do fechamento e rejeição de quem não pode montar |
| Movimento e câmera | Atravesse a trilha e a ponte, experimente Shift e Ctrl, gire a câmera e use o zoom, solte os controles, então desmonte com X | Movimento e freio previsíveis, HUD coerente, saída em chão seguro, câmera volta após respawn e montaria não entra na água |
| Vila e alimentos | Aproxime-se de Dona Lúcia, pressione E, compre feno. No haras use **Armazenar** no inventário, retire no menu Haras ou use **Alimentar** a partir do estoque com o cavalo alocado | Saldo, estoque e necessidades consistentes. Repita longe da vila e com estoque insuficiente e confirme a recusa |
| Lote e construção | Vá ao lote sinalizado com seu nome, selecione peça, gire a prévia e confirme. Tente sobrepor outra peça e remover construção de outro jogador | Só o dono confirma, apenas uma cobrança por intenção, nenhuma sobreposição. Remoção local autorizada |
| Treino | Leve o cavalo à pista. Para treino de chão, desmonte e mova-se perto dele. Para resistência, velocidade ou marcha, inicie montado e percorra a pista no andamento pedido | Conclusão precoce e tentativas sem deslocamento rejeitadas. Após tempo, trajeto e requisitos, verifique XP, fadiga, ficha e histórico |
| Reconexão e limpeza | Use **Test → Server & Clients** com dois clientes. Saia durante uma montaria, teste morte e respawn, encerre e reabra o place | Vagas retomadas, montaria liberada, clientes isolados. Em memória, parar o servidor reinicia os dados |
| Telefone | Use o emulador Device e depois um equipamento representativo. Experimente joystick, câmera por toque, interação, andamentos, desmontagem e redução de efeitos | Leia o HUD sem sobreposição, compare quantidades de partículas e registre a experiência nas telas relevantes. O salto está fechado |
| Captura QA | Só em cópia local separada, defina `EquestrianCaptureQA=true`, reinicie e vá aos Campos Selvagens. Observe com E. Teste aproximação, obstáculos e dois clientes disputando o encontro | Por padrão a captura fica fechada. A opção QA exige Studio e memória, e precisa comprovar distância, visibilidade, exclusividade e ausência de dupla concessão |
| Persistência de teste | Após passar no teste em memória, utilize um place de teste já autorizado, com ID positivo e APIs Studio habilitadas. Configure `EquestrianPersistenceTest=true`, teste com uma conta real e reinicie | Restauração de avatar, construções, plantel, carteira e inventário; nenhuma concessão inicial repetida. Use somente `Equestrian_Test_<PlaceId>`, escopo `stage13`, chave `world_v1` |
| Desempenho | Registre FPS, memória, duração de boot e tráfego com um e dois clientes. Compare travessias de streaming e tempo seco e chuvoso | Metas de 60 FPS em PC e 30 FPS no aparelho móvel representativo, condicionadas à medição real |

`EquestrianDisableVale=true` desliga o cenário em uma cópia de diagnóstico. `EquestrianCycleSeconds=120` acelera o ciclo somente para inspecionar luz e sincronização. O arquivo de place local pode ser aberto sem publicar, e apagar o estado de um teste se resume a parar a sessão em memória.
