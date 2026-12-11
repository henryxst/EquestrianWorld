# Continuidade do desenvolvimento remoto

## Estado atual

A fundação está no PR de Fase 0. O núcleo de cavalos segue na branch `dev/nucleo-cavalos`. Como o PR deste incremento tem `main` como destino, a comparação inclui os commits da fundação enquanto o PR anterior estiver aberto. A comparação incremental usa `dev/fase-0-fundacao` como base. [PR da Fase 0](https://github.com/henryxst/EquestrianWorld/pull/1) · [Comparação incremental](https://github.com/henryxst/EquestrianWorld/compare/dev/fase-0-fundacao...dev/nucleo-cavalos)

O incremento entrega criação e consultas em memória filtradas pelo proprietário, catálogo inicial do Mangalarga Marchador, validação do perfil e estado, e snapshot versão 1 com restauração validada. O adaptador Roblox fornece o relógio e o gerador de ID ao domínio. Consulte [arquitetura](docs/arquitetura.md) para os contratos.

## Verificações remotas

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · `luau tests/HorseRegistry.test.luau` | 20 aprovados e 0 reprovados. Exercita validação, autorização de consulta, imutabilidade, colisão de ID e restauração de snapshots. O relógio e o gerador de ID são injetados pela suíte. |
| Luau 0.749 · `luau-analyze` | Aprovada para módulos puros e suíte. |
| Luau 0.749 · `luau-compile` | Compilação aprovada para os arquivos Luau de produção e teste, incluindo os scripts que dependem do motor Roblox. |
| `luau --coverage ../tests/HorseRegistry.test.luau` a partir de `build/` | Cobertura de linhas instrumentadas de 135/135 no registro e 6/6 no catálogo. |
| Rojo 7.7.1 · build e sourcemap | Build concluído. Os três módulos novos aparecem nos destinos esperados do place. A suíte permanece fora da árvore Rojo. |
| Links relativos e diff Git | Aprovados. |

O Luau CLI e o Rojo são suficientes nesta etapa. Foram reaproveitados os binários disponíveis no ambiente remoto. A execução usa relógio e IDs de teste. As chamadas reais de `HttpService`, o fluxo no Studio, a persistência em DataStore, migrações futuras e a integração com assets 3D estão pendentes. Lune, StyLua, Selene e GitHub Actions ficam fora do fluxo atual.

## Próximo incremento

Avançar para inventário e equipamentos em Luau puro. Definir quantidades máximas, categorias, compatibilidade e vínculo com jogador ou cavalo. Exercitar propriedade, limites, remoção, equipar e desequipar com testes antes da integração ao motor. Manter as etapas de saúde, genética, progressão, economia, captura, haras, competições e interfaces na ordem do [roadmap remoto](docs/roadmap.md).

A retomada do Studio deve começar com a verificação do adaptador de cavalos em um place de teste. O [plano de produção da Aurora](docs/aurora.md) continua como referência para a integração visual.
