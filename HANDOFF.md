# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 5 segue em `dev/saude-e-cuidados` sobre `dev/inventario-equipamentos`. A revisão incremental usa a branch do inventário enquanto a fundação, o núcleo e o inventário permanecem em revisão. [PR #1](https://github.com/henryxst/EquestrianWorld/pull/1) · [PR #2](https://github.com/henryxst/EquestrianWorld/pull/2) · [PR #3](https://github.com/henryxst/EquestrianWorld/pull/3) · [Comparação da Etapa 5](https://github.com/henryxst/EquestrianWorld/compare/dev/inventario-equipamentos...dev/saude-e-cuidados)

A entrega inclui necessidades, evolução sob demanda, alimentação, água, higiene, descanso, esforço e seis condições de saúde de jogo. O registro continua sendo a fonte de saúde, energia e confiança. O estoque é validado e consumido na confirmação da ação. A versão de snapshot de cavalos e inventário permanece em 1. A Etapa 5 acrescenta um snapshot de cuidados e seis definições ao catálogo, totalizando 23 itens. Veja [parâmetros, decisões e contratos](docs/saude-e-cuidados.md).

## Registro de testes

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · `luau tests/HorseRegistry.test.luau` | 20 aprovados e 0 reprovados. |
| Luau CLI 0.749 · `luau tests/Inventory.test.luau` | 25 aprovados e 0 reprovados. A expectativa de tamanho do catálogo passou de 17 para 23 itens. |
| Luau CLI 0.749 · `luau tests/HorseCare.test.luau` | 22 aprovados e 0 reprovados. Usa registro e inventário reais, com relógio, aleatoriedade e falha de consumo controlados. |
| `luau --coverage` nas três suítes | Linhas instrumentadas executadas de 358/358 em `HorseCare`, 150/150 em `HorseRegistry` e 319/319 em `Inventory`. |
| `luau-analyze` e `luau-compile` | Análise dos módulos puros e suítes aprovada e compilação de todos os arquivos Luau aprovada. |
| Rojo 7.7.1 · build e sourcemap | Os dois módulos de cuidados aparecem como ModuleScripts no servidor e as suítes ficam fora do place. |
| Links internos e diff Git | Verificados. |

A análise inicial detectou chaves inferidas como `unknown` nas tabelas de água e esforço, e um acesso ao histórico bruto ao validar cooldowns. Os tipos das tabelas foram explicitados e a verificação passou a usar o histórico validado. Os testes exercitam o descarte do tempo que ultrapassa o teto offline, o bloqueio de replay e a preservação de estoque, vitais e timestamp após falha de consumo.

## Pendências de runtime

Ficam pendentes a execução do adaptador no Roblox Studio, o vínculo visual e espacial de rios e bebedouros, remotes, UI, persistência em DataStore e coordenação durável entre os três snapshots. O piloto preserva a saúde durante intervalos offline acima do teto e usa piso de 1 quando há dano em simulação ativa. A política de vida e morte fica para revisão da direção do projeto.

## Próxima etapa

Após revisão desta entrega, iniciar a Etapa 6 do [roadmap remoto](docs/roadmap.md), genética e reprodução.
