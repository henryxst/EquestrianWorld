# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 4 segue em `dev/inventario-equipamentos`, criada a partir de `dev/nucleo-cavalos`. O PR incremental compara com a branch do núcleo, pois os PRs da fundação e dos cavalos seguem abertos. Depois da integração das dependências, confira a comparação e redirecione a revisão para `main`. [PR #1](https://github.com/henryxst/EquestrianWorld/pull/1) · [PR #2](https://github.com/henryxst/EquestrianWorld/pull/2) · [Comparação da Etapa 4](https://github.com/henryxst/EquestrianWorld/compare/dev/nucleo-cavalos...dev/inventario-equipamentos)

A entrega implementa catálogo de 17 itens, bolsa por jogador, pilhas, equipamentos de cavalo e cavaleiro e snapshots versão 1. Equipamento equino consulta o `HorseRegistry` existente. O núcleo de cavalos, o catálogo de raças e a suíte anterior seguem com os mesmos arquivos. Os [contratos de inventário e equipamentos](docs/inventario-equipamentos.md) registram a API, as decisões verificadas e os slots para integração visual.

## Registro de testes

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · `luau tests/HorseRegistry.test.luau` | 20 aprovados e 0 reprovados. |
| Luau CLI 0.749 · `luau tests/Inventory.test.luau` | 25 aprovados e 0 reprovados. Exercita catálogo, criação, pilhas, limites, ownership, equipamentos, integridade, isolamento e snapshots. Usa o registro real de cavalos com IDs e relógio de teste. |
| Luau 0.749 · `luau-analyze` e `luau-compile` | Análise dos módulos puros e suítes aprovada. Compilação de todos os scripts Luau, incluindo adaptadores, aprovada. |
| `luau --coverage ../tests/Inventory.test.luau` a partir de `build/` | Cobertura de linhas instrumentadas de 314/314 no inventário e 37/37 no catálogo de itens. |
| `luau --coverage ../tests/HorseRegistry.test.luau` a partir de `build/` | Cobertura de linhas instrumentadas de 135/135 no registro e 6/6 no catálogo de raças. |
| Rojo 7.7.1 · build e sourcemap | Catálogo, inventário e adaptador encontrados como ModuleScripts nos caminhos esperados. As suítes estão fora do place. |
| Links relativos e diff Git | Aprovados. |

A checagem estática inicialmente apontou a ausência da chave opcional `horseId` no tipo inferido para uma instância guardada na bolsa. O campo foi tipado e a análise passou. Para testar rejeições sem perda, a suíte força falhas de capacidade, posse, adaptação de raça e colisões de IDs, verificando o estado depois da operação.

## Pendências de runtime

O Luau CLI e o Rojo disponíveis no Codex Web foram suficientes para as verificações desta etapa. Ficam pendentes a execução do adaptador em Roblox Studio, a sincronização para clientes, a integração visual de equipamentos, a persistência em DataStore e migrações de snapshots. A cobertura registrada mede os módulos puros. As chamadas reais de `HttpService` serão exercitadas no Studio.

## Próxima etapa

Depois da revisão desta entrega, iniciar saúde e cuidados em Luau puro. Definir tempo, necessidades, descanso, recuperação e consumo de estoque com entradas controladas e testes. A [sequência remota](docs/roadmap.md) mantém as etapas posteriores na ordem do projeto.
