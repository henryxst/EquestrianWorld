# Mundo vivo, calendário, NPCs e Reserva Selvagem

O [calendário](../src/shared/living/Simulation.luau) deriva do relógio compartilhado. Um dia visual corresponde a 3.600 s, um mês a 30 dias de jogo, uma estação a 90 e o ano a 360. Folha usa dias reais. Crescimento, saúde, gestação e treino conservam as velocidades dos respectivos domínios. O calendário é reproduzível em um job que acabou de iniciar.

A relevância detalhada começa a 72 studs e a intermediária a 144, com histerese. Próximo do jogador, o ator usa terreno, raycasts e caminho assíncrono quando a rota direta está bloqueada. Há apenas uma consulta de caminho concorrente por cena, intervalo mínimo de 1,25 s e retentativa limitada. Em distância intermediária, a cadência baixa. Quando distante, o ator mantém lógica e identidade sem instância física. [Cena](../src/server/living/LivingSceneService.luau) · [Pathfinding Roblox](https://create.roblox.com/docs/characters/pathfinding)

O [cadastro](../src/shared/living/Residents.luau) concentra identidade, nome, profissão, temperamento e posto. Seis lojas têm três atendentes escalados em janelas de 06–14, 14–22 e 22–06. O comércio usa o estoque e as tabelas de preço existentes. A marcha dos personagens é procedural com primitivas. O balcão fixo continua acessível se o ator visual estiver fora da posição. No Vale, até 16 empregados de lotes ocupados aparecem conforme relevância, mais dois moradores públicos. Na Reserva há uma guia, duas manadas e até três aves. O vento regional usa a capacidade nativa da engine. Animação importada, diálogos extensos e áudio licenciado seguem pendentes.

Os cavalos domésticos leem HorseCare e Training. A cena escolhe estados como descanso, observação social, caminhada e busca de abrigo. Ela não concede recursos, controle espacial de captura ou ganho de treino. Montaria recebe controle exclusivo, e o transporte mantém o mesmo contrato da Fase 18. A Reserva reaproveita o gerador de relevo, com seed própria e pontos de pasto, água, observação e fuga. Sua população de seis IDs é fixa. O alerta coletivo reage à distância, velocidade e pressão dos jogadores, com offsets para a separação. O alerta de cena é transitório. A confiança persistente, reservas de captura e aquisição continuam no domínio anterior, sem liberação espacial. [Contratos de manada](../src/shared/living/Reserve.luau)

## Pesquisa e licenças

| Referência consultada | Decisão |
| --- | --- |
| [Red Dead Redemption 2](https://www.rockstargames.com/reddeadredemption2), [Wild Horse Islands](https://www.roblox.com/games/6989310863/Wild-Horse-Islands) e [LCS: EQuest](https://www.roblox.com/games/75178747054941/LCS-EQuest) | Paisagem e legibilidade de fauna. Conteúdo proprietário consultado como referência |
| [Farming Simulator](https://www.farming-simulator.com/about.php?lang=en&country=us&platform=pc) e [The Sims 4](https://www.ea.com/games/the-sims/the-sims-4) | Coordenação entre rotinas, postos e atividades visíveis. Conteúdo proprietário consultado como referência |
| [ABCCMM](https://www.abccmm.org.br/principal) e [Horse care](https://en.wikipedia.org/wiki/Horse_care) | Referência de instalações, manejo e tarefas. A consulta não incluiu licença para incorporar mídia |
| [Horse behavior](https://en.wikipedia.org/wiki/Horse_behavior) e [Merck Veterinary Manual](https://www.merckvetmanual.com/behavior/normal-social-behavior-and-behavioral-problems-of-domestic-animals/social-behavior-of-horses) | Descanso, alimentação, distância, proximidade social e resposta coletiva. Durações e limiares são abstrações de jogo |
| [State](https://gameprogrammingpatterns.com/state.html), [Behavior Trees](https://arxiv.org/abs/1709.00084) e [Pathfinding Roblox](https://create.roblox.com/docs/characters/pathfinding) | Prioridades de estado explícitas, sem dependência de IA externa, e fallback de navegação |

A cena usa arte procedural do projeto e primitivas e materiais da engine Roblox. As referências não fornecem assets ao build. Identidades e dados de rotina são ficcionais para o jogo.
