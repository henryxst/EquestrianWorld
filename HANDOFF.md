# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 10 segue em `dev/haras-propriedades`, com base no commit `a538c12` de `dev/captura-domesticacao`. A Etapa 9 permanece como dependência da revisão incremental. [PR #8](https://github.com/henryxst/EquestrianWorld/pull/8)

A propriedade principal concentra expansão e construção com SEL, plantel, alocação, pastagem, estoque, manejo, treino, reprodução e consultas administrativas. A capacidade é compartilhada com mercado e captura. A restauração usa as intenções oficiais de gestação e captura e o journal de pagamentos. [Contratos, parâmetros e simulações](docs/haras-propriedades.md)

## Registro de testes

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · sete suítes anteriores | 157 regressões aprovadas e 0 reprovadas. |
| Luau CLI 0.749 · `luau tests/PropertyManagement.test.luau` | 28 testes novos aprovados, total de 185. |
| `luau --coverage` com as oito suítes | 476/481 linhas instrumentadas de PropertyManagement, 35/38 de PropertyCatalog, 51/53 de PlantelCapacity. |
| `luau scripts/simulate-properties.luau` | Seis perfis e duas execuções idênticas. Simulações anteriores de treino, economia e captura também rodaram. |
| `luau-analyze` e `luau-compile` | Análise dos módulos puros, testes e simulações aprovada. 45 arquivos Luau compilados, incluindo adaptadores Roblox. |
| Rojo 7.7.1 · build e sourcemap | Cinco ModuleScripts de propriedades verificados em `ServerScriptService.EquestrianServer.properties`. Testes e simulações fora do place. |
| Links internos e diff Git | Verificados. |

Testes com falha injetada mostraram que um débito confirmado pode sobreviver à falha de resposta. A obra passa a consultar e conferir seu recibo antes de publicar o resultado. Vincular a alocação à posse registrada evita restaurar o local antigo em caso de recompra. Restaurar reservas a partir de gestação e captura evita reativar uma tentativa cancelada a partir de um instantâneo desatualizado da propriedade. O nascimento foi confirmado com o plantel acima da capacidade.

## Pendências e sequência

A integração em memória foi validada pelo Luau CLI. A carga automática de perfil, a gravação coordenada entre serviços e DataStore dependem da camada de persistência. Não houve execução no Roblox Studio ou no Blender. Rede, painel visual, mapa, construção física e multiplayer ficam fora desta entrega. Após revisão, a próxima etapa é Competições. [Roadmap](docs/roadmap.md)
