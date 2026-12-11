# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 9 segue em `dev/captura-domesticacao`, sobre `dev/economia-comercio`. A revisão usa essa base enquanto o PR de economia e suas dependências permanecem abertos. [PR #7](https://github.com/henryxst/EquestrianWorld/pull/7)

A entrega inclui nove regiões fictícias, sorteio reproduzível de encontros, comportamento lógico, reservas, consumo idempotente de alimento e aquisição com origem persistente. O mercado aplica espera provisória de 24 horas para anunciar animais domesticados. [Contratos, parâmetros e resultados das simulações](docs/exploracao-domesticacao.md)

## Registro de testes

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · registro, inventário, cuidados, reprodução, treino e economia | 134 regressões aprovadas e 0 reprovadas. |
| Luau CLI 0.749 · `luau tests/WildEncounters.test.luau` | 23 testes aprovados e 0 reprovados. |
| `luau --coverage` com as sete suítes | Encontros 548/549, aquisição 30/30 e regiões 22/22 linhas instrumentadas executadas. |
| `luau scripts/simulate-capture.luau` | Sete cenários lógicos, 5.000 amostras de raridade e duas execuções finais idênticas. |
| `luau-analyze` e `luau-compile` | Análise dos módulos puros, testes e simulações e compilação Luau aprovadas. |
| Rojo 7.7.1 · build e sourcemap | Quatro módulos de exploração verificados no servidor. Testes e simulação fora do place. |
| Links internos e diff Git | Verificados. |

A análise estática revelou tipos incompatíveis entre projeções de encontro e recibos, e exigiu tipos explícitos na lista e nos limites de restauração. As consultas foram separadas e tipadas. O teste de alimento precisou esperar a redução do medo antes da oferta, preservando a regra do domínio. Os testes simularam falhas antes e depois do registro, débito de alimento adiantado, aquisição concorrente e revenda após a espera.

## Pendências e sequência

Distância e visibilidade foram exercitadas com dependências simuladas. O adaptador espacial, remotes, mapas, animações e multiplayer real aguardam teste no Roblox Studio. Persiste a necessidade de salvar revisões coordenadas em DataStore. Após revisão, a próxima etapa é Haras e Propriedades. [Roadmap](docs/roadmap.md)
