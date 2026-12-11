# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 8 segue em `dev/economia-comercio`, sobre `dev/treinamento-progressao`. A revisão usa essa base enquanto o PR de treinamento e suas dependências permanecem abertos. [PR #6](https://github.com/henryxst/EquestrianWorld/pull/6)

Este incremento entrega a moeda virtual SEL, carteiras, preços do NPC, loja, avaliação econômica, mercado de cavalos e comércio bilateral de um item ou pilha por SEL. Os snapshots usam recibos e revisões para conferir saldos e titularidade. A venda preserva ID, linhagem, genética, estado de cuidados, experiência e histórico de treino. [Contratos, parâmetros e simulação](docs/economia-comercio.md)

## Registro de testes

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · registro, inventário, cuidados, reprodução e treino | 109 regressões aprovadas e 0 reprovadas. |
| Luau CLI 0.749 · `luau tests/Economy.test.luau` | 25 testes aprovados e 0 reprovados. |
| `luau --coverage` com as seis suítes | Economia 463/468, regras 33/33 e adaptação de mercado equino 15/15 linhas instrumentadas executadas. |
| `luau scripts/simulate-economy.luau` | Seis cenários. Duas execuções finais produziram a mesma tabela. |
| `luau-analyze` e `luau-compile` | Análise dos módulos puros, testes e simulações e compilação Luau aprovadas. |
| Rojo 7.7.1 · build e sourcemap | Quatro módulos econômicos verificados no servidor. Testes e simulação fora do place. |
| Links internos e diff Git | Verificados. |

A análise estática apontou a origem de genótipo restaurado, o retorno opcional da tabela de preços e os retornos de callbacks protegidos. Os tipos foram corrigidos. A regressão de transferência ajustou a verificação ao erro de autorização real do serviço. Os testes injetaram falhas de entrega e transferência, uma compra concorrente durante confirmação e snapshots adiantados de estoque e cavalos. Os balanços preparados só foram publicados nas operações completadas. A simulação de revenda repetida retirou 460 SEL no total e confirmou que reenvios devolvem o recibo original.

## Pendências e sequência

Os contratos cobrem atomicidade em memória. DataStore, coordenação entre servidores, interfaces e remotes aguardam as etapas de integração. Escrow durável e troca de lotes mistos ficam para um incremento posterior. Após revisão, a próxima etapa é Captura e Domesticação. [Roadmap](docs/roadmap.md)
