# Aurora · revisão local sem arreios

**Para aprovação visual.** A candidata é uma égua castanha independente, numa única malha com um material. Foi preparada no Blender 4.3.2 a partir de uma cópia da V2, mantendo os dois GLBs de origem byte a byte. Nenhum Cube, rig, skin ou animação foi usado nesta revisão.

![Perfis e vistas de três quartos da V2 original, V1 doadora e candidata local](aurora-revisao/comparativo.png)

## O que mudou

- **Remoção de cavaleiro e arreios.** A inspeção por conectividade mostrou que 3.137 vértices da V2, depois da soldagem diagnóstica, faziam parte do mesmo componente principal. Ele incluía cavalo, cavaleiro e equipamento. Apagar uma ilha isolada não devolveria o dorso nem liberaria o focinho. Na cópia de trabalho, a malha nua da V1 forneceu a base anatômica e o UV. Uma faixa limpa da garupa da V2 ajustou 18 vértices da nova superfície por projeção lateral limitada em espaço alinhado. A geometria final é predominantemente da V1, com correções e uma transferência localizada da V2.
- **Olhos e pálpebras.** Reduzi a área branca aparente e pintei íris castanha, pupila horizontal, reflexo discreto e pigmentação periorbital. Ajustei o volume da região ocular pelo lado esquerdo e direito sem adicionar objetos oculares separados.
- **Focinho e pescoço.** Fiz ajustes discretos no volume do focinho e na espessura da garganta. A nova cor destaca narinas, comissura e transição de pele escura. A crista foi levantada suavemente na direção da cernelha, mantendo os contornos existentes da crina.
- **Cauda e textura.** Removi a pigmentação clara do comprimento inferior, mantive variação escura para leitura das mechas e trouxe a ponta ligeiramente para trás dos jarretes. O atlas repintado cobre pelagem, olhos e focinho. Um mapa de rugosidade separado deixa o pelo menos brilhante que o olho e elimina contribuição metálica. Para a referência de LCS: EQuest, examinei a arte pública e apliquei a ideia de uma silhueta de cabeça legível, contraste quentes/frios e aparência de material coerente. A pelagem castanha e as formas da Aurora foram mantidas. [Referência pública de LCS: EQuest](https://www.roblox.com/games/75178747054941/LCS-EQuest)

![Detalhes de cabeça e cauda antes e depois da reconstrução](aurora-revisao/detalhes.png)

A comparação de corpo usa a mesma escala ortográfica, enquadramento, iluminação e nível de chão estimado. Os detalhes da cabeça da V1 e da candidata usam também um alvo fixo. Os renders vieram dos GLBs reimportados. Malhas e texturas de origem seguem o registro de procedência da produção experimental. [Histórico e licenças](aurora-v2.md)

## Verificação e limites

| Propriedade reimportada | Resultado |
| --- | --- |
| Malha / material / UV | 1 / 1 / 1 |
| Triângulos | 6.411 |
| Imagens embutidas | 2 de 1024 × 1024, cor e rugosidade |
| Skin / clipe | 0 / 0 |
| Caixa XYZ no Blender | 0,2491 × 1,0130 × 0,8290 em unidades normalizadas |
| Topologia | Um componente principal após remover duas ilhas pequenas da doadora. Foram registradas 138 arestas abertas e 209 não manifold no total, incluindo as abertas. Sete triângulos ainda ficam abaixo do limiar de área do inspetor. |

A candidata é para avaliação de silhueta e acabamento. Ainda é necessário fechar ou justificar aberturas, revisar o contorno das orelhas, a transição da crina no pescoço e juntas antes de testar deformação. Para calibrar os 1,60 m previstos, marcar cernelha e piso anatômicos após aprovação da silhueta. O valor Z da caixa inclui a cabeça e não mede a cernelha. [Relatório da reconstrução](aurora-revisao/reconstrucao.json) · [Inspeção do GLB](aurora-revisao/malha-reimportada.json)

## Reproduzir a candidata

Com os dois GLBs originais já baixados do Thrixel, execute em uma pasta de saída nova.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/rebuild_aurora_review.py -- build/aurora/source/aurora-v2-thrixel.glb build/aurora/source/bay-mangalarga-mare-detailed.glb build/aurora/revisao-local
blender -b --factory-startup --python-exit-code 1 -P tools/blender/review_horse.py -- build/aurora/revisao-local/Aurora_Revisao.glb build/aurora/revisao-local-vistas --front=-Y --ortho-scale 1.46 --head-center 0 -0.391 0.683 --samples 32
```

A saída contém `Aurora_Revisao.blend`, `Aurora_Revisao.glb` e os atlas `Aurora_BaseColor.png` e `Aurora_Roughness.png`. O repositório guarda as pranchas, os relatórios e os scripts. Os binários de revisão ficam na área de build até a decisão sobre a procedência da doadora e distribuição do candidato. O GLB de gameplay permanece pendente de aprovação.
