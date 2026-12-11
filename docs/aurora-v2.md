# Aurora V2 · revisão da geometria

**Decisão proposta ao supervisor.** Rejeitar a escultura V2 como base da Aurora. Ela preservou o cavaleiro e os arreios da fotografia e está em movimento. A V1 continua a referência disponível para corrigir a cabeça, o pescoço, a crina e a cauda. Nenhum asset foi habilitado para o jogo.

A [revisão local sem arreios](aurora-revisao.md) registra a candidata posterior à V2 original e suas pranchas.

## Ficha experimental

Égua adulta Mangalarga Marchador, castanha de extremidades pretas, crina preta longa e cauda preta longa. A meta de arte é **1,60 m na cernelha**. O padrão oficial consultado traz 1,46 m como altura ideal e 1,54 m como máxima de registro definitivo para fêmeas. A meta da personagem é uma escolha de design e não descreve conformidade fenotípica oficial. Peso, pedigree e marcas definitivas permanecem em aberto. [Padrão da raça ABCCMM](http://leia.abccmm.org.br/portal/regulamentos/padraodaraca.pdf)

## Evidências de Blender

Na comparação, a V1 está à esquerda e a V2 à direita. São renders de GLBs reais em Cycles CPU, na mesma escala de enquadramento, vista ortográfica, nível de chão estimado e iluminação neutra. As unidades de cada arquivo ainda são normalizadas.

![V1 à esquerda e V2 à direita](aurora-v2/comparativo.png)

As pranchas mostram, em ordem, lateral esquerda, lateral direita, frente, traseira, três quartos, cabeça, membros, wireframe lateral e wireframe das articulações. [Vistas V1](aurora-v2/vistas-v1.png) · [Vistas V2](aurora-v2/vistas-v2.png)

| Medição | V1 | V2 experimental |
| --- | ---: | ---: |
| Triângulos | 6.447 | 6.384 |
| Vértices importados | 6.612 | 6.577 |
| Faces de área abaixo de 1e-10 em unidades do modelo | 28 | 0 |
| Vértices coincidentes por tolerância de arredondamento | 3.403 | 3.300 |
| Malhas / materiais / UVs | 1 / 1 / 1 | 1 / 1 / 1 |
| Imagens com dados | 2 de 1024 × 1024 | 2 de 1024 × 1024 |
| Rig / skin / clipes | 0 / 0 / 0 | 0 / 0 / 0 |
| Caixa em Blender XYZ, unidades do arquivo | 0,2491 × 1,0030 × 0,8290 | 1,0045 × 0,3026 × 0,8167 |

GLB usa +Y para cima. O Blender convertido usa +Z para cima, com frente observada −Y na V1 e −X na V2. O limite inferior é zero nos dois arquivos e permite enquadrar as vistas. A altura total da V2 inclui o cavaleiro. A escala anatômica, o plano pelos quatro cascos e a cernelha ainda precisam de marcação manual numa malha isolada e em repouso. Vértices coincidentes podem aparecer em costuras de UV ou normais. Conferir in situ antes de unir. UV presente e ausência de faces degeneradas na V2 são evidências técnicas isoladas. Interseções internas e deformação ainda precisam de revisão. [Relatório V1](aurora-v2/malha-v1.json) · [Relatório V2 e ensaio FBX](aurora-v2/malha-v2.json) · [Manifesto experimental](aurora-v2/manifesto.json)

O FBX de diagnóstico da V2 reimportou no Blender com 6.384 triângulos, mesma caixa no limite do teste, um material, um UV e duas imagens de 1024 × 1024 presentes. A parte visual foi julgada no GLB. A reimportação prova transporte de geometria e arquivos, sem avaliação no importador Roblox. O FBX e os renders individuais ficam em `build/aurora/` e podem ser reproduzidos com o script abaixo.

| Região | V1 observada | V2 e decisão |
| --- | --- | --- |
| Cabeça, olhos, orelhas | Olho esbranquiçado e muito exposto no render. Fronte, pálpebras e focinho pedem planos mais naturais e uma expressão menos artificial. | Cabeça parcialmente encoberta pela cabeçada e pelo cavaleiro. Difícil aprovar focinho, narinas, lábios e pálpebras a partir dessa malha. |
| Pescoço, ombro e cernelha | Pescoço largo na transição para o peito e cernelha pouco legível em perfil. A crina recortada esconde parte da linha superior. | Pose em movimento e equipamento mudam a silhueta. A inserção da nuca, linha do pescoço e cernelha precisam ser isoladas antes de qualquer medida. |
| Tronco, lombo e garupa | Volume de tronco e garupa disponível para comparação lateral. Delimitar escápula, cernelha, lombo, flanco e volta posterior em vistas cruzadas. | Sela, cavaleiro e estribos cobrem dorso, flanco e parte do encontro do ombro. A única malha, apenas com um objeto e material, impede tratar a cena como um cavalo isolado. |
| Membros e cascos | Quatro pernas são discerníveis nas vistas combinadas. O perfil lateral esconde o par oposto. Inspecionar espaço interno, soldra, jarrete, quartelas e bases dos cascos antes de retopologizar. | Anterior flexionado e cascos em alturas diferentes. Os pontos de apoio e angulações em repouso não podem ser confirmados. |
| Crina, cauda e pelagem | Castanha e extremidades escuras. Crina em mechas grossas descontínuas e manchas claras no extremo da cauda. | Mechas arrastadas pela pose e ponta da cauda clara. Há marcas claras incorporadas nos membros. Não adotar como ficha individual. |

## Origem, referências e custo

- Padrão da ABCCMM, para marcos de cabeça, pescoço, cernelha, tronco, angulações e dimensões, e dissecação equina da Universidade de Minnesota, para distinguir as cadeias dianteiras e traseiras. Vistas frontal e traseira do modelo foram avaliadas no Blender. Ainda faltam fotografias autorizadas da égua em posição neutra nessas vistas, incluindo um detalhe útil dos cascos. [ABCCMM](http://leia.abccmm.org.br/portal/regulamentos/padraodaraca.pdf) · [University of Minnesota](https://vanat.ahc.umn.edu/ungDissect/)
- A pelagem castanha foi lida pelas extremidades pretas e pelo contraste com o corpo. A colagem enviada serviu à revisão visual de proporções, cabeça, membros e topologia. Somente a fotografia de Olímpia de Clarion foi fornecida à tentativa Thrixel. H. Stickel colocou a fotografia em domínio público. Ela mostra cavaleiro e arreios e foi uma escolha inadequada para condicionar uma égua isolada. [Olímpia de Clarion](https://commons.wikimedia.org/wiki/File:Ol%C3%ADmpia_de_Clarion.jpg) · [UC Davis, Agouti](https://vgl.ucdavis.edu/test/agouti-horse) · [Conformação lateral, Wikimedia Commons, CC BY-SA](https://commons.wikimedia.org/wiki/File:Mangalarga_Marchador_Conforma%C3%A7%C3%A3o.jpg)
- LCS: EQuest e Wild Horse Islands foram referências públicas de apresentação e leitura de silhueta na distância de jogo. Nenhum recurso de jogo entrou na escultura. [LCS: EQuest](https://www.roblox.com/games/75178747054941/LCS-EQuest) · [Wild Horse Islands](https://www.roblox.com/games/6989310863/Wild-Horse-Islands)
- O Thrixel informa que os objetos 3D do plano gratuito são disponibilizados sob CC BY 4.0 com crédito ao Thrixel e ressalva sobre direitos de terceiros. Os binários GLB permanecem no serviço e no diretório de inspeção. Crédito das figuras renderizadas e das malhas: Thrixel. Crédito da fotografia usada para a V2: H. Stickel. A proveniência e a licença individual da V1 devem ser confirmadas antes de redistribuição como asset do jogo. [Termos do Thrixel](https://thrixel.com/terms-of-service) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- O conector confirmou uma única tentativa em conta gratuita. A operação com imagem fornecida era descrita como 8 Cubes. O saldo observado caiu de 239 para 220, diferença de 19 Cubes, superior ao teto de 11. O conector não forneceu conta discriminada para atribuir a diferença. Nenhuma tentativa, refinamento, conversão cobrada ou compra foi realizada depois da discrepância.

## Plano de correção e prompt externo

**A · editar cópia da V1.** É a melhor candidata atual por já estar isolada e em repouso. Revisar primeiro planos de mandíbula, olhos e pálpebras, perfil nasal, leveza do pescoço e cernelha. Remover manchas claras das texturas sem pintar sobre costuras. Conferir separação entre membros e apoio dos cascos. Só depois marcar cernelha e solo e aplicar escala uniforme. Para Roblox, documentar a correspondência de unidades num teste de escala conhecido no importador em fase posterior.

**B · nova geração.** Foi tentada uma vez com material autorizado. O condicionamento preservou a cena montada apesar do prompt. Uma futura execução depende de nova autorização, custo total confirmado e fotografia autorizada de um único cavalo isolado e parado. **C · malha existente licenciada.** Considerar se houver anatomia e separação de membros superiores à V1, arquivo editável e direitos demonstrados. A revisão não selecionou nem adquiriu um modelo dessa categoria.

Prompt para o supervisor, caso a alternativa B venha a ser autorizada:

> Uma égua adulta Mangalarga Marchador castanha, isolada, vista em três quartos, parada em piso plano com quatro cascos separados e visíveis. Estrutura atlética e elegante, cabeça triangular equina com testa larga, chanfro quase reto, narinas e lábios naturais, olhos escuros laterais com pálpebras naturais, orelhas eretas e bem inseridas. Pescoço de curvatura moderada, cernelha distinta, ombros inclinados, caixa torácica profunda, lombo curto e garupa suavemente inclinada. Membros proporcionais com carpos, soldras, jarretes, boletos, quartelas e cascos anatomicamente reconhecíveis. Crina e cauda longas pretas e extremidades pretas. Sem cavaleiro, sela, cabeçada, rédeas, cenário ou base. Uma única égua, iluminação neutra e pelagem fosca natural.

## Reprodução e portão de qualidade

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/review_horse.py -- build/aurora/source/bay-mangalarga-mare-detailed.glb build/aurora/v1 --front=-Y --ortho-scale 1.46
blender -b --factory-startup --python-exit-code 1 -P tools/blender/review_horse.py -- build/aurora/source/aurora-v2-thrixel.glb build/aurora/v2 --front=-X --ortho-scale 1.46
blender -b --factory-startup --python-exit-code 1 -P tools/blender/review_horse.py -- build/aurora/source/aurora-v2-thrixel.glb build/aurora/fbx-v2 --front=-X --skip-renders --check-fbx
blender -b --factory-startup --python-exit-code 1 -P tools/blender/inspect_asset.py -- --manifest docs/aurora-v2/manifesto.json --report build/aurora/manifesto-validado.json
```

Arquivos fonte disponíveis para inspeção pelo Thrixel. [Download do GLB V1](https://api.thrixel.com/api/v1/7b89d28f-7dc5-40b6-867d-54309c8b5e2f/download?format=glb&quality=full) · [Download do GLB V2, tentativa rejeitada](https://api.thrixel.com/api/v1/e3ad17f7-48c7-4820-9d65-72df9a7e3dbb/download?format=glb&quality=full)

O ensaio foi executado com Blender 4.3.2 e Python 3.12.14. O inspetor aceitou o manifesto pendente e o revisor recusou um GLB malformado. A bateria remota passou com 317 testes, cinco simulações, análise Luau, Rojo, verificação de links e fixture Blender. Os manifests e renders estão sob documentação, fora do mapeamento Rojo.

A aprovação visual é responsabilidade do supervisor e do usuário. Rigging, skinning, animação, marcha picada, montaria, Roblox Studio e publicação continuam após o portão.
