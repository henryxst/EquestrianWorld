# Equestrian World

## Fase 19 · Mundo vivo

[Rotinas, funcionários, manadas e três builds locais](docs/fase19-living-world.md).

## Fase 18 · Universo e propriedades

Projetos separados para o Vale e o Centro Comercial, com estrutura para cinco destinos futuros. A montagem de cada cenário ocorre em Play. [Relatório, artefatos e roteiro](docs/fase18-multiplace-premium.md)

## Evolução visual do Vale · Fase 17

A versão de revisão inclui serras, várzea, trilhas, vegetação variada, construções rurais e perfis gráficos. Aprovada em testes remotos e ainda pendente de experiência física no Studio. [Relatório técnico](docs/fase17-vale.md) · [Planta e relatório visual](docs/fase17-visual.md)

## Piloto do Vale · Fase 16

A branch `dev/fase16-mundo-jogavel` amplia a fundação com o Vale dos Marchadores, cenário de 384 × 384 studs gerado no Studio, haras, vila, montaria provisória e trilha. A aprovação física ainda está pendente. [Matriz e evidências](docs/fase16-mundo.md) · [Windows e Studio](docs/teste-studio-fase16.md)

Jogo equestre original para Roblox Studio, desenvolvido em Luau. A proposta combina exploração de campo, doma gradual, montaria e cuidado de cavalos com criação, genética, administração de haras e multiplayer. LCS: Equestre e Wild Horse Islands são referências de gênero. O mundo, os cavalos, os sistemas, a interface e os recursos visuais terão desenvolvimento próprio.

A Fase 0 entrega documentação e uma estrutura Rojo com pontos de entrada de servidor e cliente. O desenvolvimento remoto acrescenta um registro de cavalos em memória, um inventário por jogador, catálogos iniciais e simulação de cuidados para cavalos. Aurora é a primeira égua planejada para validar anatomia, deformação, marcha picada e importação.

## Estrutura

| Diretório | Destino |
| --- | --- |
| `src/server` | `ServerScriptService.EquestrianServer` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.EquestrianClient` |
| `src/shared` | `ReplicatedStorage.EquestrianShared` |
| `docs` | Especificação e continuidade da produção |
| `tests` | Suíte Luau executada fora do place |

## Fundação remota v0.1.0

As 15 etapas foram consolidadas em `main`. A integração dos sistemas e documentação auditados termina no commit `8bac576ad3698275175c3eaecf1e31aa6a78d3f4`. A tag `v0.1.0-remote-foundation` identifica o commit final do pacote. A validação remota aprovou 317 testes, cinco simulações, o build Rojo e o ensaio FBX sintético. O roteiro do Windows leva ao primeiro teste em memória no Roblox Studio. O modelo e a montaria física da Aurora aguardam produção e validação. [Auditoria geral](docs/auditoria-geral.md) · [Primeira execução no Windows](docs/primeira-execucao.md)

## Testar lógica pura

Use o Luau CLI 0.749 a partir da raiz do repositório.

```sh
luau tests/HorseRegistry.test.luau
luau tests/Inventory.test.luau
luau tests/HorseCare.test.luau
luau tests/Breeding.test.luau
luau tests/HorseTraining.test.luau
luau tests/Economy.test.luau
luau tests/WildEncounters.test.luau
luau tests/PropertyManagement.test.luau
luau tests/Competitions.test.luau
luau tests/InterfaceExperience.test.luau
luau tests/WorldPersistence.test.luau
luau tests/PersistenceIntegration.test.luau
luau tests/VisualContracts.test.luau
luau scripts/simulate-training.luau
luau scripts/simulate-economy.luau
luau scripts/simulate-capture.luau
luau scripts/simulate-properties.luau
luau scripts/simulate-competitions.luau
```

Para executar a bateria reproduzível com Python 3.10 ou superior, use `python scripts/verify.py` com Git, Luau e Rojo no `PATH`. Veja as opções de LSP e Blender no [roteiro de primeira execução](docs/primeira-execucao.md).

Consulte [HANDOFF.md](HANDOFF.md) para versões, medição de cobertura e limites da validação remota.

## Montar e abrir o place

Use Rojo 7.7.1, a versão validada nesta fase. O build pode rodar em terminal. Para executar os scripts com APIs Roblox, abra o arquivo gerado no Roblox Studio.

```sh
mkdir -p build
rojo build default.project.json -o build/EquestrianWorld.rbxlx
```

No Studio, pressione **Play** para acessar o Caderno do Haras com sessão de jogo em memória. Procure por `[Equestrian World] Servidor iniciado.` e `[Equestrian World] Cliente iniciado.` no **Output**. Para edição sincronizada, rode `rojo serve default.project.json` e conecte o plugin Rojo em um place local de teste.

## Documentação

- [Auditoria geral](docs/auditoria-geral.md)
- [Matriz de requisitos](docs/matriz-requisitos.md)
- [Riscos e pendências](docs/riscos-e-pendencias.md)
- [Plano de produção visual](docs/plano-producao-visual.md)
- [GDD](docs/gdd.md)
- [Arquitetura](docs/arquitetura.md)
- [Contratos de inventário e equipamentos](docs/inventario-equipamentos.md)
- [Contratos de saúde e cuidados](docs/saude-e-cuidados.md)
- [Genética, reprodução e crescimento](docs/genetica-reproducao.md)
- [Treinamento, progressão e simulação](docs/treinamento-progressao.md)
- [Economia, mercado e comércio](docs/economia-comercio.md)
- [Exploração, captura e domesticação](docs/exploracao-domesticacao.md)
- [Haras, fazendas e propriedades](docs/haras-propriedades.md)
- [Competições, campeonatos e eventos](docs/competicoes-eventos.md)
- [Interfaces, HUD e experiência](docs/interfaces-experiencia.md)
- [Persistência, integração e segurança](docs/persistencia-seguranca.md)
- [Contratos 3D, rig e montaria](docs/contratos-3d.md)
- [Pipeline 3D e portões de qualidade](docs/pipeline-3d.md)
- [Direção artística](docs/direcao-artistica.md)
- [Roadmap](docs/roadmap.md)
- [Plano de produção da Aurora](docs/aurora.md)
- [Continuidade e validação](docs/continuidade.md)
- [Regras de contribuição e automação](AGENTS.md)

O repositório oficial é [henryxst/EquestrianWorld](https://github.com/henryxst/EquestrianWorld). Trabalhe em branch de desenvolvimento e submeta alterações por pull request à branch que contém o último incremento do qual a entrega depende.

A documentação da carreira e os quatro Places especializados estão no [relatório da Fase 20](docs/fase20-equestrian-career.md).
