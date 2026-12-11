# Primeira execução no Windows e Roblox Studio

Use Windows PowerShell ou PowerShell 7. Confirme as ferramentas antes do clone, abra um terminal novo se alterar o `PATH` e use versões equivalentes às da auditoria. Instale apenas se faltar. Git for Windows, Rojo CLI 7.7.1, o plugin Rojo para sincronização e Luau CLI 0.749 são obtidos das respectivas distribuições. A automação opcional usa Python 3.10 ou superior, somente com biblioteca padrão. [Git](https://git-scm.com/download/win) · [Rojo](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) · [Luau](https://github.com/luau-lang/luau/releases/tag/0.749) · [Instruções do Studio](https://create.roblox.com/docs/studio/setup)

```powershell
Get-Command git, rojo, luau, luau-analyze, luau-compile
git --version
rojo --version
luau --help

git clone https://github.com/henryxst/EquestrianWorld.git
Set-Location EquestrianWorld
git fetch --prune origin
git switch main
git status --short --branch

New-Item -ItemType Directory -Force build | Out-Null
rojo build default.project.json -o build/EquestrianWorld.rbxlx
if ($LASTEXITCODE -ne 0) { throw 'Falha no build Rojo' }
rojo sourcemap default.project.json --output build/sourcemap.json
if ($LASTEXITCODE -ne 0) { throw 'Falha no sourcemap Rojo' }

Get-ChildItem tests -Filter *.test.luau | Sort-Object Name | ForEach-Object {
    & luau $_.FullName
    if ($LASTEXITCODE -ne 0) { throw "Falha na suíte $($_.Name)" }
}
```

A `main` contém a fundação consolidada. Use `git switch --detach v0.1.0-remote-foundation` se precisar reproduzir exatamente o pacote. O place gerado inclui scripts e contratos. A Aurora, o mapa e as animações definitivas aguardam produção. Para executar tudo em um comando com Python instalado, rode `py -3 scripts/verify.py`. A análise Roblox adicional admite `--lsp` e `--definitions` juntos. Use os tipos Roblox da versão compatível com o LSP. Para testar FBX, passe `--blender` com o executável local. O script gera os resultados em `build/audit`. [Automação](../scripts/verify.py) · [Luau Language Server](https://github.com/JohnnyMorganz/luau-lsp)

## Roteiro de primeira sessão

| Ordem | Ação | Evidência esperada |
| --- | --- | --- |
| 1 | Abra `build/EquestrianWorld.rbxlx` como arquivo local no Studio. Se quiser editar sincronizado, rode `rojo serve default.project.json` e conecte o plugin no mesmo projeto. | Explorer mostra `ReplicatedStorage.EquestrianShared`, `ServerScriptService.EquestrianServer` e `StarterPlayer.StarterPlayerScripts.EquestrianClient`. |
| 2 | Verifique os dois pontos de entrada e o modo de armazenamento padrão. Execute **Play**. | Output mostra `[Equestrian World] Servidor iniciado.` e `[Equestrian World] Cliente iniciado.`. `EquestrianTransport` e seus três eventos aparecem em runtime. |
| 3 | Abra o Caderno do Haras. Selecione a égua de cadastro e confira ficha, saúde, aparência, inventário, carteira e haras inicial. | Sessão temporária pronta, dados vazios representados claramente e modelo pendente quando indisponível. Os cadastros lógicos iniciais são exemplos de jogo. |
| 4 | Compre feno, alimente, equipe ou retire um item e inicie treino de chão. Teste ação bloqueada, revisão antiga e atualização do painel. | A alteração do servidor e a confirmação usam a mesma intenção. Avisos distinguem confirmação da sessão e salvamento pendente. |
| 5 | Inicie **Servidor e Clientes** com dois clientes de teste. Compare identidade, plantéis, leituras, intenção duplicada, latência e saída de um cliente. | Cada cliente recebe seus próprios dados. O servidor mantém autoridade sobre os recursos. Captura espacial, comércio bilateral, premiação pelo cliente e montaria física permanecem fechados. |
| 6 | Pare a sessão e confira Output. Reabra o teste em memória e reconecte. | Sem dados persistidos de uma sessão em memória para outra. Depois, em place isolado, repetir com persistência de teste e verificar que a concessão inicial não se repete. |
| 7 | Use emulação de telefone no Studio. Complete a sequência de toque, navegue com controle e revise texto, áreas seguras e câmera. | Tarefa concluída com controles responsivos, sinalização de erro e layout legível. Registre aparelho físico quando testar desempenho. |

### Quando algo falhar

- Comando ausente. Confirme o executável e o `PATH` com `Get-Command`. Se extraiu ZIP, use o caminho completo ou o argumento `--luau-dir` do verificador.
- Place abre sem scripts. Confira se o arquivo veio de `default.project.json` na raiz, se é o build recém-gerado e se o Explorer mostra os destinos citados.
- Plugin sem conexão. Confirme que `rojo serve` está ativo, a porta que ele anuncia e o projeto aberto. O arquivo `.rbxlx` funciona para testar sem o plugin.
- Interface não carrega. Registre Output de cliente e servidor, verifique `EquestrianTransport` durante **Play** e teste uma nova sessão em memória antes de mudar configuração.
- DataStore real. Só após validar memória, e mediante autorização, use um place de teste com ID, habilite APIs do Studio nesse place e use o atributo `EquestrianPersistenceTest`. Valide `Equestrian_Test_<PlaceId>`, escopo `stage13` e chave `world_v1`. A revisão no ambiente remoto não executou Windows, Studio nem DataStore. [Persistência de teste](persistencia-seguranca.md)
