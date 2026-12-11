# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 11 segue em `dev/competicoes-eventos`, com base no commit `70cab7b` de `dev/haras-propriedades`. A Etapa 10 permanece como base da revisão incremental. [PR #9](https://github.com/henryxst/EquestrianWorld/pull/9)

O piloto admite marcha picada, marcha batida, exposição morfológica, enduro e três tambores. O catálogo também prepara prova funcional, salto, adestramento, corrida e evento especial. O serviço cobre inscrições, avaliação, campeonato, premiação, histórico e reputação. Consulte as fontes ABCCMM, FEI e NBHA, os critérios de jogo e o balanceamento. [Contratos e referências](docs/competicoes-eventos.md)

## Registro de testes

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · oito suítes anteriores | 185 regressões aprovadas e 0 reprovadas. |
| Luau CLI 0.749 · `luau tests/Competitions.test.luau` | 35 testes novos aprovados, total de 220. |
| `luau --coverage` com as nove suítes | 539/553 linhas instrumentadas de Competitions, 105/105 de CompetitionCatalog e 9/9 de CompetitionProjections. |
| Simulações | Sete perfis de competição, duas saídas idênticas e quatro simulações anteriores reexecutadas. |
| `luau-analyze` e `luau-compile` | Análise estática dos módulos puros, testes e simulações aprovada. 52 arquivos Luau compilados, incluindo os adaptadores Roblox. |
| Rojo 7.7.1 · build e sourcemap | Quatro ModuleScripts de competições confirmados em `ServerScriptService.EquestrianServer.competitions`. Simulações e testes fora do place. |
| Links internos e diff Git | Verificados. |

A saúde passou a ser conferida antes da partida e no encerramento. Um impedimento na partida permanece registrado mesmo se o cavalo se recuperar antes da avaliação. Testes com falhas reproduziram o pagamento parcial de um pódio, a falha após esforço e o reembolso de uma inscrição cujo snapshot ainda a mostrava ativa. A recuperação reutiliza recibos de carteira e de HorseCare. A venda conserva o histórico pelo ID do cavalo e invalida inscrições da posse anterior.

## Pendências e sequência

A validação ocorreu com Luau CLI e montagem Rojo. A execução no Roblox Studio, sincronização multiplayer, DataStore, autenticação de remotes, habilidade do cavaleiro, cronometragem física e validação biomecânica dos apoios continuam pendentes. Depois da revisão desta entrega, a próxima etapa é Interfaces. [Roadmap](docs/roadmap.md)
