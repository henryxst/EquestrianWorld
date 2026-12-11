# Interfaces, HUD e experiência do jogador

> Este documento registra a Etapa 12. O bootstrap atual conecta as projeções e o perfil em memória. [Integração da Etapa 13](persistencia-seguranca.md)

O **Caderno do haras** é a interface nativa do Equestrian World. O bootstrap do cliente inicia no menu principal com o aviso **Demonstração · dados de exemplo**. Jogar abre o HUD. O botão do HUD abre o caderno, e Continuar retoma a última área visitada durante a sessão. Configurações oferece retorno ao menu inicial.

## Fatia implementada

| Área | Consulta e interação disponíveis | Operações de jogo preparadas |
| --- | --- | --- |
| Menu e HUD | Jogar, continuar, voltar ao HUD, abrir caderno, configurações, ajuda e créditos. O HUD mostra nome, saldo, cavalo ativo, saúde, energia, confiança e indicação de atividade ou interação. | O locutor visual pode exibir velocidade, andamento, energia e disponibilidade de desmontagem quando existir uma projeção autorizada da montaria. |
| Cavalos e ficha | Pesquisa textual, filtros de raça, sexo, fase de vida, especialização e disponibilidade, paginação, seleção do cavalo ativo e abas Perfil, Desempenho, Especializações e Histórico. A ficha tem espaço reservado para visualização 3D. | O painel usa a posse confirmada ao consultar dados reais. Selecionar o cavalo ativo é uma preferência local da interface. |
| Saúde e cuidados | Saúde, alimentação, hidratação, higiene, energia, fadiga, estresse, condição corporal, condições simuladas e histórico; ligação pela ficha do cavalo. | Solicitações de alimentação, hidratação, higiene e descanso. |
| Inventário e equipamentos | Grade e detalhes, pilhas ou instâncias, quantidade, capacidade, categorias, pesquisa, durabilidade e ocupação dos slots. Sela, cabeçada e rédeas, cabresto, manta, proteção da cabeça e pés usam o catálogo já cadastrado. | Solicitações de uso, guarda, retirada, equipar e desequipar. A compatibilidade final continua no inventário do servidor. |
| Mercado e comércio | Loja, cavalos anunciados, pesquisa, filtros, ordenação por nome ou preço, valor anunciado, estimativa e saldo em SEL. Comércio bilateral consulta um código de oferta e exibe partes, versão, valor, quantidade, estado e expiração. | Comprar e vender itens, solicitar compra de cavalo, preparar anúncio, cancelar anúncio e confirmar ou cancelar oferta versionada. A edição de preço de um anúncio futuro precisa de um contrato de cotação ou oferta própria. |
| Genética e reprodução | Pelagem registrada, potencial disponível, habilidades adquiridas separadas, pai, mãe, avós conhecidos e descendentes acessíveis. Visão do ciclo, gestação, previsão, vagas, potros, histórico e possíveis reprodutores. | Solicitar cobertura usando os IDs dos reprodutores. Elegibilidade é recalculada pelo servidor e as previsões são sinalizadas como estimativas. |
| Treinamento | Catálogo do serviço, duração base, faixa de intensidade, requisitos, XP, condicionamento, fadiga, recuperação, atividade e histórico. | Iniciar sessão leve ou solicitar cancelamento. Ações intensivas e conclusão da sessão continuam sob controle do serviço. |
| Haras | Propriedade, especialização, nível, ocupação, reservas, instalações, construções, melhorias, estoque, plantel, gestações, reputação, receitas, despesas e patrimônio. | Construir, melhorar, expandir, alocar cavalo selecionado e retirar itens empilháveis do armazém. |
| Exploração | Região, encontro visível, comportamento, medo, confiança, progresso, requisitos de aproximação e ações permitidas. | Observar, aproximar e cancelar. O adaptador de mundo deve verificar acesso, presença e estado da reserva. |
| Competições | Agenda, modalidades, categoria, requisitos, taxas, vagas, resultados, prêmios, campeonatos, títulos e histórico. Marcha picada e marcha batida aparecem primeiro no exemplo. | Solicitar inscrição e cancelar. Pontuação ilustrada é identificada como simulação lógica. |

No modo atual funcionam navegação, seleção, abas, pesquisa, filtros, paginação, configurações e descarte de avisos. Mutadores de jogo aparecem como indisponíveis. As ações demonstradas não mexem em carteira, estoque, registros, classificação ou serviços reais. O teste exercita confirmação e processamento com um adaptador de teste independente.

## Sistema de design e controles

`Theme` centraliza cor, fonte, espaçamento, arredondamento por componente e alvos de toque. `Components` centraliza botões, cartões, abas, painéis, progresso, textos e estados, listas, filtros via botões, campos, avisos e confirmações. A hierarquia lembra um caderno de manejo, com título em Garamond e corpo em Gotham. Verde escuro e creme compõem a navegação, as áreas de leitura usam papéis claros, sálvia marca seleção e terracota sinaliza o modo de sessão. Estados usam texto mesmo quando a cor muda. Nenhuma imagem, fonte externa, marca ou ID de asset foi importado.

| Par cromático | Contraste calculado em sRGB |
| --- | ---: |
| Texto sobre a superfície de leitura | 12,38:1 |
| Creme sobre verde escuro | 7,81:1 |
| Texto de botão ativo sobre sálvia | 5,13:1 |
| Texto de controle indisponível sobre fundo neutro | 4,94:1 |

A interface usa `ScreenGui` com `CoreUISafeInsets`, coluna lateral no desktop e navegação horizontal abaixo de 820 unidades lógicas. O conteúdo principal e as abas podem rolar. A grade usa uma a três colunas conforme a largura. A área interativa parte de 44 unidades em escala integral e os dispositivos táteis mantêm escala mínima de 100%. `UIScale` altera a escala do painel com compensação da área total. Volume geral, música, efeitos, texto ampliado e redução de movimento são preferências da sessão. A interface atual é estática e o áudio de jogo está por integrar.

Teclado usa M para abrir ou recolher, Tab e Shift+Tab para percorrer ações e Enter para ativar. No controle, o direcional move o foco, A aciona botões e B volta ou dispensa a confirmação. Toque e mouse usam `Activated`. A confirmação isola o foco; seleção e cancelamento não dependem só da cor. O teste Luau verifica a escolha de layout para celular, tablet, notebook e desktop. A aparência, a ordem de foco percebida e o gesto de rolagem ainda precisam ser conferidos nessas telas no Studio.

## Contrato de comunicação

- **Navegação e leitura.** `InterfaceModel` valida a rota, IDs, filtro, pesquisa, ordenação e página. O contrato de resposta v1 leva modo, rota, revisão monotônica, estado, HUD e até 12 cartões por página. O esquema copia apenas títulos, rótulos, atributos de apresentação, abas e ações previstas. Identidade, autorização e preço efetivo são responsabilidade do servidor. Nenhum snapshot integral ou campo genético bruto é enviado.
- **Dados reais.** `InterfaceService.new()` oferece uma função de leitura para um `Player` resolvido pelo servidor. Ela liga registro de cavalos, cuidados, inventário, economia, genética, reprodução, treinamento e propriedades. Consultas privadas verificam `Registry.get(owner, id)`. Ofertas usam a autorização bilateral de `Economy.getOffer`. Exploração e competições têm dependências opcionais para projeções autorizadas de encontro, agenda e histórico. Essas dependências precisam ser ligadas por um integrador de servidor. A interface não lista genótipos de encontros, sorteios, reservas de terceiros ou snapshots. Nenhum canal de rede foi instalado.
- **Intenções.** `kind`, `target`, `reference` opcional, `version` quando exigida e `requestId` são os campos aceitos. Os controles de quantidade operam uma unidade por intenção neste piloto. Uma oferta bilateral sempre traz a versão exibida. A configuração futura precisa derivar o solicitante do `Player`, revalidar catálogo, posse, preço, saldo, estoque, elegibilidade, versão, distância quando aplicável e limites de frequência antes de chamar o domínio. Um recibo é identificado por jogador e chave de requisição. Respostas trazem `requestId`, `ok` e um código seguro.
- **Concorrência de UI.** `InterfaceController` invalida leituras ao trocar de rota, rejeita revisões antigas e aceita uma resposta por tentativa. Falha de atualização mantém a última leitura e bloqueia ações. Só uma intenção fica pendente, fechamentos bloqueiam atualizações da página antiga e uma resposta incerta permite consultar novamente com a mesma chave. A confirmação se refere ao cartão vigente. O transporte futuro deve implementar o prazo e encerrar os callbacks com sucesso, falha ou timeout. O controlador oferece cancelamento no teardown e guarda até três avisos agrupados.
- **Separação.** `DemoData` contém somente exemplos estáticos. O adaptador `Demo` é de leitura e o controlador bloqueia qualquer tentativa de escrita em modo demo. O bootstrap não cria perfil, cavalo, item, saldo, instância de RemoteEvent ou carregamento de DataStore. `InterfaceApp` atualiza HUD, navegação, avisos e corpo separadamente conforme o estado e limpa conexões de entrada ao destruir a interface. Mudanças de aba ou seleção de item atualizam apenas a seção correspondente.

## Referências consultadas

Consulta em 11 de dezembro de 2026. As imagens das duas experiências Roblox foram vistas como referências de ambientação. Nenhuma delas foi usada como modelo de tela ou incorporada ao projeto.

- **LCS: EQuest, Lake County Stables.** Página oficial e imagem de divulgação com o cavalo em primeiro plano. A referência reforçou reservar o centro da tela para o cenário e o animal. [Roblox](https://www.roblox.com/games/75178747054941/LCS-EQuest)
- **Wild Horse Islands.** Página oficial e imagem de exploração e captura. A referência ajudou a definir uma área de encontro separada do painel do haras. [Roblox](https://www.roblox.com/games/6989310863/Wild-Horse-Islands)
- **Rival Stars Horse Racing.** Página da PikPok com manejo, plantel e treino. Serviu para comparar a organização das atividades equestres. [PikPok](https://www.pikpok.com/games/rival-stars-horse-racing/)
- **Farming Simulator.** Página oficial de apresentação e índice da galeria. A referência de gerenciamento rural orientou agrupar estoque, área e finanças por propriedade. [GIANTS Software](https://www.farming-simulator.com/about.php?lang=en&country=us&platform=pc)
- **Final Fantasy XIV.** Guia oficial de mercado e filtros com exemplos da interface. Serviu para distinguir categoria, pesquisa, preço e detalhe da oferta. [Guia de mercado](https://na.finalfantasyxiv.com/uiguide/item/) · [Filtros](https://na.finalfantasyxiv.com/uiguide/item/item-market/market_search.html)
- **Roblox Creator Hub.** Guias de elementos de interface, dimensionamento, áreas seguras, acessibilidade e entrada por toque, teclado e controle. [Interface](https://create.roblox.com/docs/ui) · [Dimensionamento](https://create.roblox.com/docs/ui/size-modifiers) · [Áreas seguras](https://create.roblox.com/docs/reference/engine/enums/ScreenInsets) · [Acessibilidade](https://create.roblox.com/docs/production/publishing/accessibility) · [Entrada](https://create.roblox.com/docs/input) · [Controle](https://create.roblox.com/docs/input/gamepad) · [Input Action System](https://create.roblox.com/docs/input/input-action-system)
