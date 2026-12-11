# Fase 17 · Relatório visual e licenças

A identidade do Vale usa paredes caiadas, madeira escura nos pontos de manejo, tijolo e telhados terrosos. As lojas de alimentos, equipamentos e cavalos receberam verde oliva, azul acinzentado e terracota. A serra tem afloramentos mais claros. Na várzea, a cor passa do verde de pastagem para a mata e a faixa úmida. As referências ajudaram a orientar a implantação e o clima. Nenhuma imagem, marca, textura ou planta de terceiros foi incorporada ao mundo.

## Evidências derivadas do gerador

| Arquivo | Como ler |
| --- | --- |
| [Planta geral](../artifacts/Vale-Fase17-planta.png) | Relevo amostrado de 2 em 2 studs, curvas de nível, terrenos, trilhas, vegetação e destinos da seed 72151 |
| [Haras e vila comercial](../artifacts/Vale-Fase17-haras-vila.png) | Projeção das bases dos sete edifícios, do spawn e dos três pontos de interação comercial |
| [Cortes do rio e lago](../artifacts/Vale-Fase17-cortes.png) | Perfis de terreno e água, incluindo a altura do tablado. Mostra a malha analítica aproximada antes da conversão para voxels de 4 studs |

As imagens são prévias técnicas geradas pelo exportador Luau. Cores de mapa ajudam na leitura de biomas e fachadas. As vistas aéreas reais, volumes das baias, floresta, noite, amanhecer, chuva e montaria precisam de capturas manuais no Studio.

```sh
mkdir -p build
luau scripts/export-vale-layout.luau > build/vale-fase17.tsv
python scripts/render-vale-layout.py build/vale-fase17.tsv build
```

A ferramenta local de visualização usa NumPy e Matplotlib. Esses pacotes não são dependências do jogo, dos testes Luau ou do build Rojo.

## Referências consultadas

| Fonte | Direção adotada | Licença e uso |
| --- | --- | --- |
| [LCS: EQuest](https://www.roblox.com/games/75178747054941/LCS-EQuest) | Leitura dos cavalos e de instalações a partir da altura da câmera | Propriedade de terceiros. Referência visual |
| [Wild Horse Islands](https://www.roblox.com/games/6989310863/Wild-Horse-Islands) | Conexão entre exploração e destinos identificáveis | Propriedade de terceiros. Referência visual |
| [Rival Stars Horse Racing](https://pikpok.com/games/rival-stars-horse-racing/) | Hierarquia visual entre circulação, instalações e silhuetas equinas | Propriedade de terceiros. Referência visual |
| [ABCCMM](https://www.abccmm.org.br/principal) | Contexto de haras e Mangalarga Marchador, com separação entre manejo, pista e exposição | Site institucional. Referência de operação, sem uso de marca ou imagens |
| [Fazenda Santa Clara](https://pt.wikipedia.org/wiki/Fazenda_Santa_Clara) e [arquitetura colonial brasileira](https://pt.wikipedia.org/wiki/Arquitetura_colonial_do_Brasil) | Beiral, varanda e volumes rurais em escala menor para o jogo | Texto da Wikipédia sob CC BY-SA. Mídias têm licenças individuais e nenhuma foi incorporada |
| [Serra da Canastra](https://pt.wikipedia.org/wiki/Parque_Nacional_da_Serra_da_Canastra) e [Cerrado](https://pt.wikipedia.org/wiki/Cerrado) | Campos abertos, planos de serra, pedras, estratos de vegetação e corredores próximos da água | Texto da Wikipédia sob CC BY-SA. Referência paisagística, sem cópia de uma área real |
| [Estrada Real](https://pt.wikipedia.org/wiki/Estrada_Real) e [Caminho Velho](https://pt.wikipedia.org/wiki/Caminho_Velho) | Caminhos de terra com ramificações curtas para instalações rurais | Texto da Wikipédia sob CC BY-SA. Referência para tipologia de caminhos |
| [Roblox Creator Docs · Terrain](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/Terrain.yaml) | Canais de voxels de solo e água, região alinhada e resolução de 4 studs | Referência de API. Nenhum código ou conteúdo da documentação foi incorporado |

## Ativos incluídos

| Recurso | Origem e direitos |
| --- | --- |
| Edificações, ponte, vegetação e acessórios | Forma e composição próprias em Luau, montadas com primitivas e materiais fornecidos pela engine Roblox. Nenhum modelo importado |
| Tipografia de placas, água, luz e nuvens | Recursos nativos do Roblox, conforme disponibilidade e condições da plataforma |
| Textura de chuva | `rbxasset://textures/particles/sparkles_main.dds`, recurso integrado da engine já usado na Fase 16 |
| Música, água, pássaros, chuva, vento, ambiente rural, passos e portas | Nenhum arquivo distribuído nem asset cadastrado. O catálogo de ambiente está desabilitado |
| Cavalo provisório | Primitivas próprias da Fase 16, identificadas como provisórias. A produção da Aurora definitiva permanece suspensa |
