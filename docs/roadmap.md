# Roadmap de desenvolvimento remoto

## Fase 19 · Mundo vivo

O incremento introduz [rotinas de NPC, automação, folha e Reserva de observação](fase19-living-world.md). Produção avançada segue as fases próprias.

## Fase 18 · Universo e experiência

O Vale e o Centro Comercial têm builds independentes. A revisão cobre território, handoff, interface e testes em memória. A produção completa de NPCs e funcionários, reprodução, competições especializadas e Aurora permanece nas fases próprias. [Estado detalhado](fase18-multiplace-premium.md)

A ordem abaixo vale enquanto o trabalho estiver restrito ao Codex Web e ao GitHub. Cada incremento deve ter contratos documentados, testes de lógica pura e validação de entradas desde o início. Arte, execução no Roblox Studio e aprovação visual voltam quando houver acesso às ferramentas e aos ativos.

| Etapa | Entrega e critério de passagem |
| --- | --- |
| 1 · Fundação | Estrutura Rojo, arquitetura e abertura para revisão da fundação. |
| 2 · Contratos | Tipos e catálogo inicial versionados, com parâmetros de jogo explícitos. |
| 3 · Núcleo de cavalos | Criar, consultar, validar e restaurar um registro básico de cavalos em testes Luau. Validado remotamente antes da Etapa 4. |
| 4 · Inventário e equipamentos | Catálogo piloto, pilhas, limites, compatibilidade, propriedade e equipamentos validados em Luau. Validado remotamente no incremento anterior. |
| 5 · Saúde e cuidados | Simulação temporal, alimentação, hidratação, higiene e condições em recuperação validadas remotamente. Validado remotamente no incremento anterior. |
| 6 · Genética e reprodução | Linhagem, herança, reprodução e crescimento validados em Luau com aleatoriedade reproduzível. Validado remotamente no incremento anterior. |
| 7 · Treinamento e progressão | Sessões, curvas, limites e idempotência validados em Luau, com simulação de seis perfis. Validado remotamente no incremento anterior. |
| 8 · Economia | Carteiras, loja, mercado equino, oferta bilateral e reconciliação validados remotamente. Validado remotamente no incremento anterior. |
| 9 · Captura e domesticação | Encontros regionais, reservas, domesticação e reconciliação de aquisições validados em Luau na entrega anterior. |
| 10 · Haras e propriedades | Propriedade inicial, construção, alocação, estoque, administração e capacidade integrada validados em Luau na entrega anterior. |
| 11 · Competições | Cinco modalidades piloto, elegibilidade, julgamento, prêmios, histórico e campeonatos validados em Luau na entrega anterior. |
| 12 · Interfaces | Menu, HUD e telas nativas com demonstração, projeções e estados verificados em Luau e Rojo. Entrega anterior. Aprovação visual depende do Studio. |
| 13 · Persistência e segurança integradas | Perfis versionados, agregado coordenado, sessões cercadas, remotes e piloto conectado. Validados em Luau e Rojo. PR #12 da cadeia de revisão. DataStore e sincronização real dependem da engine. |
| 14 · Contratos 3D | Contratos Luau, reserva de montaria, catálogo, análise de marcha, documentação e ensaio FBX sintético. PR #13 da cadeia de revisão. Aurora e validação física aguardam produção e Studio. |
| 15 · Auditoria | Auditoria remota, correções, matriz de requisitos, automação, guia Windows e plano da primeira fatia. Incremento atual em revisão. |

## Retomada da produção visual

Após a revisão, seguir o [plano de produção visual](plano-producao-visual.md) e aplicar o [plano da Aurora](aurora.md) e montar uma cena compacta com piquete e trilha. Validar anatomia, skinning, marcha picada, importação e montagem com dois clientes, incluindo respawn, desconexão e disputa pela mesma égua. Depois da validação da fatia descrita no [GDD](gdd.md), avançar para exploração e doma com ativos, haras persistente e multiplayer expandido.

## Fase 20 · Carreira, centros especializados e mercado

Carreira e finanças com dados do servidor, quatro Places especializados em Play local e modos opcionais de mostra e mercado em memória. Avançar para a revisão de dois clientes e validação de navegação. Manter premiação, captura espacial, leilões, comércio e serviços distribuídos sob os critérios dos [sinalizadores](feature-flags.md). [Relatório e artefatos](fase20-equestrian-career.md)
