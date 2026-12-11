# Aurora · acabamento para revisão

Ajuste visual sobre a malha gerada por imagem no Thrixel. A crina recebeu fios pintados e brilho controlado. Os olhos castanhos têm íris e pupila com bordas mais definidas, pálpebras sombreadas e um pequeno reflexo. A pelagem recebeu cor mais quente, variação local e um novo mapa de rugosidade, com metalicidade zero. A luz principal quente, o preenchimento e a contraluz produzem volumes e sombra de contato no chão. Piso e luzes existem apenas na cena de renderização.

![Aurora com acabamento revisado, sem arreios](aurora-estudio.png)

[Comparação do corpo inteiro](comparativo.png) · [Detalhes dos dois lados da cabeça](detalhes.png) · [Validação numérica](validacao.json) · [Registro da escultura original](../README.md)

O GLB reimportado contém uma malha, um material, duas texturas de 1024 × 1024 e **6.350 triângulos**. O inventário das posições, UVs e orientação de face é igual ao do GLB original com arredondamento a seis casas decimais. O exportador gerou quatro vértices indexados a mais nas costuras. A crina e as pálpebras foram refinadas na textura. A silhueta e a abertura geométrica das pálpebras permanecem as do modelo original. O byte a byte do GLB original foi preservado. Não houve gasto de Cubes.

Para reproduzir com Blender 4.3.2, use o GLB original do registro acima e uma pasta de saída vazia.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/finish_aurora_image_guided.py -- build/aurora-image-guided/aurora-image-guided.glb build/aurora-image-guided/acabamento
blender -b --factory-startup --python-exit-code 1 -P tools/blender/review_horse.py -- build/aurora-image-guided/acabamento/Aurora_Acabamento.glb build/aurora-image-guided/acabamento-vistas --front=+X --studio --samples=40 --head-center 0.36 -0.056 0.733 --view three-quarter-right --view head --view head-right
```

O script produz o GLB e o Blend editável, além dos atlas. O modelo continua sem arreios e aguarda aprovação visual antes do rigging.
