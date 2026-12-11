# Interface, componentes, controles e realismo

A interface mantém o Caderno do Haras como superfície de gestão. Verde floresta e oliva destacam navegação e ações. Papel quente, couro e terracota dão contraste de leitura sem depender só de cor. Garamond marca títulos e Gotham labels e controles. Os estados de carregamento, falha, confirmação e indisponibilidade continuam explícitos. O mundo produzido em Play pode aparecer ao fundo do menu.

| Componente | Comportamento |
| --- | --- |
| Introdução e atalhos | Jogar, Continuar, Meu personagem, haras, mapa territorial, regiões, configurações, ajuda e créditos |
| Personagem | Nomes e paletas permitidos pelo servidor, confirmação, prévia 3D rotativa do avatar local e preservação do avatar Roblox. Cabelo, roupas e acessórios vêm do avatar equipado do Roblox. Catálogo próprio de cosméticos aguarda assets e políticas de moderação |
| HUD | Carteira, acesso ao Caderno e ao mapa, localização, horário, clima e indicadores de sessão |
| Montaria | Cavalo, andamento real do controlador, velocidade, saúde, energia, saciedade, hidratação e sessão de treino. Controles móveis aparecem quando a montaria está ativa |
| Inventário e saúde | Filtros, categorias, item ativo, capacidade, confirmação, manuseio e tratamento existentes. A carteira e os atributos vêm de projeções do servidor |
| Central de cavalos | Busca, filtros de raça, sexo, idade, especialização, disponibilidade e localização. Ficha, pedigree e reprodução usam dados conhecidos. A prévia utiliza apenas o modelo provisório correspondente e disponível no lugar |
| Território e construção | Mapa derivado das rotas e rio da seed, seleção de parcela, estado, preço, entrada para editor e confirmação. Estado de minha propriedade aparece com texto |
| Universo e mercado | Sete destinos com disponibilidade, atividades e estação; catálogo comercial e imobiliário; preparação com até dois cavalos em modo de teste configurado |
| Configurações | Escala, contraste e movimento do Caderno, áudio previsto e qualidade baixa, média, alta ou Ultra. O teto da engine é respeitado. Sensibilidade própria, layout remapeável e áudio licenciado ficam pendentes |

Toque usa os controles nativos Roblox para joystick e câmera. O painel contextual usa controles maiores e rolagem para deixar espaço para o cenário. No PC, montaria usa E, Shift, Ctrl e X. No celular, acelerador de andamento, redução, freio e desmontagem seguem o contexto. O salto continua fechado, inclusive na montaria. A câmera mantém a lógica nativa Roblox para rotação e zoom, e reduz ou desativa a transição ao montar conforme a preferência.

## Realismo e fontes

O Vale preserva relevo, vegetação, chuva e materiais da Fase 17. O Centro Comercial reaproveita a biblioteca de construção rural e suas cores. Pisos, detalhes de textura e silhuetas permanecem em materiais nativos. O trailer e o modelo equino provisório usam peças próprias. A Fase 18 não incorpora modelos, texturas, mídia ou áudio externos. O catálogo de áudio da Fase 17 segue vazio e desativado.

| Fonte consultada | Uso e licença |
| --- | --- |
| [Rival Stars Horse Racing](https://pikpok.com/games/rival-stars-horse-racing/) | Referência para hierarquia visual na ficha animal. Conteúdo proprietário observado como referência |
| [Farming Simulator](https://www.farming-simulator.com/about.php?lang=en&country=us&platform=pc) | Referência para organização de catálogo rural. Conteúdo proprietário observado como referência |
| [Arquitetura colonial do Brasil](https://pt.wikipedia.org/wiki/Arquitetura_colonial_do_Brasil) | Referência de beirais e fachadas rurais. Texto sob CC BY-SA e nenhuma mídia incorporada |
| [ViewportFrame](https://create.roblox.com/docs/reference/engine/classes/ViewportFrame) | Contrato de API para modelo local. O jogo reaproveita o avatar equipado e o placeholder próprio |

Veja o [padrão visual do Vale](fase17-visual.md), a [planta técnica](../artifacts/Universo-Fase18-planta.png) e a [documentação dos componentes anteriores](interfaces-experiencia.md). As imagens são derivadas do gerador e possuem o rótulo de prévia técnica.
