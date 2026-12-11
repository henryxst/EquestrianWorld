# Pipeline de produção e validação 3D

## Seleção e preservação

1. Receba o pacote original sem alterações. Registre autoria, origem, versão, data e prova de licença. Confirme uso comercial, modificação, redistribuição pelo fluxo do Roblox e atribuição. Aquisição paga exige autorização.
2. Priorize modelo licenciado com rig e ações compatíveis, depois rig licenciado sem ações suficientes, depois malha licenciada. Avalie modelo gerado por IA com direitos documentados antes de decidir pela modelagem manual. Compare anatomia da égua, topologia, UV, materiais, texturas, arquivos editáveis, escala, rig, pesos e animações.
3. Inspecione o original. Trabalhe numa cópia que preserve ações, rest pose, dobras, eixos locais, bone roll, escala, constraints, controles e deformadores. Densidade alta inicia um ensaio de redução; conserve a geometria fonte e compare silhueta, UVs, rig e deformação antes e depois. Use triângulos onde a deformação permitir. Inspecione faces degeneradas, vértices coincidentes, normais, costuras, proporções e interseções em pose neutra e em movimento.
4. Controle os quatro cascos de forma independente. Use IK e pole targets para apoio, FK para pose e transições, e limite amplitudes pela referência real. Confira inversões nos quatro membros em extensão e flexão. Faça o bake avaliado na armature de exportação. Controles e constraints permanecem no Blender. A exportação leva raiz, deformadores e a hierarquia exigida.
5. Pinte pesos normalizados, elimine vértices sem osso elegível e influência cruzada. Revise pressão e volume em escápula, carpo, boleto, virilha, joelho posterior, jarrete, pescoço, cauda e orelhas sob amplitude real. Faça ensaio isolado de cada membro e teste apoio unilateral, máxima flexão e máxima extensão. A contagem automatizada auxilia a revisão da malha deformada.

## Análise da marcha

A ABCCMM descreve picada e batida como andamentos simétricos de quatro tempos, com apoios laterais e diagonais intercalados por tríplices. O padrão indica predominância de apoio diagonal na batida, e distribuição proporcional com possível ligeira predominância lateral na picada. Uma análise biomecânica de 135 animais montados observou predomínio lateral na amostra de picada e predomínio diagonal na de batida. Use as distinções para escolher o material de referência e verificar cada clip separadamente. Quatro tempos exigem contatos dissociados. Registre a ordem, o intervalo e a duração de cada apoio a partir da gravação autorizada da própria referência. [Padrão da raça, §§ VIII–IX](http://leia.abccmm.org.br/portal/regulamentos/padraodaraca.pdf) · [Santos et al., análise cinemática e definições de apoio](https://www.mdpi.com/2076-2615/16/23/3887)

Passo é simétrico a quatro tempos. Trote agrupa pares diagonais em dois tempos. O galope a três tempos descrito pela ABCCMM é o `Canter` do catálogo. `Gallop` representa o galope rápido e requer captura própria. Picada e batida têm planilhas, clipes e decisões de aprovação independentes. Compare cadência, proporção de apoio, balanço e comportamento do tronco em condições de pista e velocidades comparáveis. [Trote](https://www.britannica.com/science/trot) · [Galope e extensão para quatro tempos](https://www.britannica.com/science/gallop)

1. Obtenha autorização para análise. Arquive gravação original, origem, licença, lado da câmera, ângulo, distância, piso, andamento, velocidade medida (quando houver), escala de calibração e oclusões. Use vista lateral com os quatro cascos distinguíveis e vistas complementares. Mantenha o original fora da edição.
2. Rode `ffprobe -v error -select_streams v:0 -show_entries stream=avg_frame_rate,r_frame_rate,nb_frames,duration -of json referencia.mp4`. Compare taxas e inspecione timestamps reais com `ffprobe -v error -select_streams v:0 -show_frames -show_entries frame=best_effort_timestamp_time -of csv referencia.mp4`. Para taxa variável registre o mapeamento de timestamps e gere uma cópia de análise de taxa constante. Confirme a taxa no Editor de Vídeo do Blender. Exporte captura e render da animação com a mesma base de tempo para a comparação.
3. Selecione vários ciclos completos, de um evento de referência ao próximo evento equivalente. O intervalo de cada ciclo é `[first, stop)` em quadros, sem repetir o fechamento. Marque o primeiro quadro de contato e o primeiro quadro sem contato de cada casco, além de avanço, flexão e extensão no balanço. Para altura e inclinação do tronco, use marcos anatômicos fixos, escala calibrada e amostras ordenadas. Marque eventos ocluídos como incertos na planilha e substitua o ciclo se não puder validar os oito eventos binários.
4. Transcreva os eventos confirmados para `Footfall.Cycle`. `analyze` calcula duração, cadência, intervalos entre batidas, regularidade, suspensão global, proporção de apoio, balanço e pares em contato lateral/diagonal. `compare` alinha ciclos pelo contato dianteiro esquerdo e apresenta diferenças de fase por casco, apoio, cadência e amplitude do tronco. Compare referência com render com rig visível ao lado, em velocidade normal e lenta. Inspecione balanço, colocação dos cascos e estabilidade do tronco. Faça a prova de deslizamento e terreno com deslocamento real na engine.
5. Guarde a planilha, a política de quadros, o parecer comparativo e os links acessíveis como evidência da animação. Fotografias sem ciclo completo servem à anatomia. Nenhum vídeo de marcha da Aurora foi recebido nesta etapa.

Formatos de anotação para planilha ou CSV, com células pendentes até medir.

| Tabela | Colunas |
| --- | --- |
| Referência | `source,license,left_or_right,camera_angle,ground,calibration_m,fps,frame_timebase,occlusion` |
| Ciclos | `source,cycle_id,gait,first,stop,observed_stride_m,measured_speed_mps` |
| Eventos | `cycle_id,frame,hoof,kind,angle_degrees,confidence,note`. Use `LF/RF/LH/RH`, ou seja dianteiro esquerdo e direito e posterior esquerdo e direito. `kind` é `contact`, `lift`, `advance`, `flexion` ou `extension`. Identifique na nota a articulação medida. |
| Tronco | `cycle_id,frame,height_m,pitch_degrees,landmark` |

## Exportação e importação

- Na cópia, selecione malha, armature deformadora e marcadores. Registre versão do Blender, unidades, escala do objeto, orientação, pivô e comprimento de referência. Registre preset FBX por importador. Para o fixture em Blender 4.3.2, a ida usou metros, escala global 1, `-Z` para frente e `Y` para cima no preset FBX, sem ossos de ponta adicionais e bake sem simplificação. A volta usou `anim_offset=0` para preservar quadros 1–24. Esses parâmetros descrevem o ensaio circular no Blender. Conferir frente, escala e eixos com o importador que receber a Aurora.
- Exporte ações bakeadas separadas quando o destino exigir. Reimporte em cena limpa. Compare matriz de repouso, escala, as três dimensões, bone map, pesos, materiais, UVs, texturas, pontos de attachment, quadro inicial, amplitude e deformação com a cópia de exportação. Arquive o preset e preserve as ações editáveis e o original.
- No Studio e em um place isolado, importe a malha e os clipes no mesmo rig. Verifique versão e opções do Importador 3D, frente, altura, pivô, eixos, hierarquia, pontos de influência, normais, texturas, permissões e propriedade de animações. Recrie attachments a partir do mapa se o importador descartar vazios. Reproduza todos os clipes em servidor e clientes e confirme alinhamento de marcadores com cascos e cavaleiro antes de atribuir IDs. O estágio remoto atual validou somente Blender para Blender.
- Se a altura ou a direção divergir, retorne à cópia e ajuste um parâmetro por vez. Se o mesh chegar sem deformação, confira bone map, grupos de vértices, compatibilidade, bake e o rig selecionado no importador. Se apenas o tempo divergir, compare FPS, offset, intervalo de quadros e ação ativa. Se um material faltar, recupere seus arquivos e licença no pacote. Registre cada tentativa e reabra apenas os portões afetados com as novas evidências.

## Portões de aprovação

Cada portão registra responsável, evidência rastreável e resultado próprio. Uma falha crítica bloqueia o ativo antes do próximo portão. Ensaios sintéticos continuam marcados como `fixture`.

| Portão | Evidência |
| --- | --- |
| Anatomia e silhueta | Vistas comparativas autorizadas, aprumos e proporções coerentes com raça, sexo e idade. |
| Topologia | Relatório, malha fonte preservada, deformações extremas, costuras, normais e UV verificadas. |
| Rig | Mapa e hierarquia, eixos e escala, quatro cadeias independentes e attachments localizados. |
| Skinning | Ensaios dos quatro membros e do eixo, influências e inspeção visual deformada. |
| Animações | Clipes no catálogo, loops, transições, poses, eventos, velocidade de referência e versão de rig. |
| Marcha picada | Ciclos autorizados medidos e comparados, quatro contatos dissociados, apoio, balanço e estabilidade sem escorregamento no teste visual. |
| Exportação | Cópia, logs, preset, bake, reimportação e comparativo de estrutura, tempo e deformação. |
| Roblox | Importação, rig, reprodução e permissões verificados em place de teste. |
| Montaria | Encaixe do cavaleiro, dois clientes, disputa, terreno, desmontagem obstruída, morte, respawn e desconexão. |
| Desempenho | Benchmark com perfil de cliente e servidor, streaming, física, GPU, memória e limite de cavalos visíveis. |

A especificação do Roblox consultada limita malhas individuais a 20 mil triângulos e vértices com skin a até quatro influências. Metas iniciais para o piloto são 8–12 mil triângulos totais no cavalo próximo, até dois materiais principais e texturas base de até 1024 por 1024 para o primeiro teste móvel. Compare LOD médio e distante preservando silhueta, principais ossos e continuidade de animação. Teste 1, 4, 8 e 16 cavalos em quadro, a 25, 75 e 150 studs, com e sem animações, e com dois clientes. Use dispositivos móveis representativos, aquecimento, MicroProfiler e estatísticas de memória, cadência de quadros, física e rede. Teste entrada e saída da região com streaming e recuperação de anexos. Os números são condições propostas de ensaio e serão ajustados após medição. [Especificações de malha Roblox](https://create.roblox.com/docs/art/modeling/specifications) · [Otimização](https://create.roblox.com/docs/performance-optimization/design)

## Reprodução do ensaio remoto

A partir da raiz, com Luau CLI 0.749 e Blender 4.3.2.

```sh
mkdir -p build/visual-fixture
luau scripts/export-rig-map.luau > build/visual-fixture/rig-map.json
blender --background --factory-startup --python-exit-code 1 \
  --python tests/blender/roundtrip_fixture.py -- \
  --rig-map build/visual-fixture/rig-map.json --output build/visual-fixture
blender --background --factory-startup --python-exit-code 1 \
  --python tools/blender/inspect_asset.py -- \
  --input build/visual-fixture/technical_fixture.blend \
  --manifest build/visual-fixture/technical_fixture.json \
  --report build/visual-fixture/inspected.json
```

O inspetor lê `.blend` sem salvar e abre com scripts desativados. Inventaria unidades, hierarquia de ossos e matriz de repouso, attachments nomeados `ATT__`, intervalo de ações, pesos, escalas, dimensões, texturas, UVs e geometria. A inspeção do manifesto identifica arquivos ausentes ou externos e exige evidência da licença de pacotes em revisão ou aprovados. A saída JSON é evidência técnica para revisão. A avaliação de silhueta, cinemática, qualidade do skinning e direitos sobre o material recebido ainda depende de revisão humana.

## Fontes consultadas

- Laboratório de anatomia veterinária da Universidade de Minnesota. Inspeção da musculatura, esqueleto e membros do cavalo para distinguir as cadeias escapular, carpal, patelar e do jarrete. [Equine ungulate dissection](https://vanat.ahc.umn.edu/ungDissect/)
- ABCCMM. Padrão racial, seções VIII e IX. Santos et al. Quantificação do apoio lateral, diagonal e tríplice em cavalos marchadores montados. [Padrão da raça](http://leia.abccmm.org.br/portal/regulamentos/padraodaraca.pdf) · [Artigo e metodologia](https://www.mdpi.com/2076-2615/16/23/3887)
- Encyclopaedia Britannica. Trote de dois tempos por pares diagonais e galope rápido que pode dividir o par diagonal, formando quatro tempos. [Trot](https://www.britannica.com/science/trot) · [Gallop](https://www.britannica.com/science/gallop)
- Blender. Manual de skinning, pintura de pesos, IK, ações e FBX, e a implementação do plugin usada para conferir opções da versão 4.3.2. [Skinning](https://projects.blender.org/blender/blender-manual/raw/branch/main/manual/animation/armatures/skinning/index.rst) · [Weight Paint](https://projects.blender.org/blender/blender-manual/raw/branch/main/manual/sculpt_paint/weight_paint/introduction.rst) · [IK](https://projects.blender.org/blender/blender-manual/raw/branch/main/manual/animation/constraints/tracking/ik_solver.rst) · [Ações](https://projects.blender.org/blender/blender-manual/raw/branch/main/manual/animation/actions.rst) · [FBX](https://projects.blender.org/blender/blender-manual/raw/branch/main/manual/files/import_export/fbx.rst) · [Plugin FBX 4.3.2](https://github.com/blender/blender/blob/v4.3.2/scripts/addons_core/io_scene_fbx/__init__.py)
- Roblox Creator Hub. Rig e skin, importação, tipos de instância do motor de animação, colisões e autoridade de rede. [Rigging](https://create.roblox.com/docs/art/modeling/rigging) · [Importador 3D](https://create.roblox.com/docs/studio/importer) · [Animação](https://create.roblox.com/docs/animation) · [AnimationController](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/AnimationController.yaml) · [Animator](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/Animator.yaml) · [Bone](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/Bone.yaml) · [Attachment](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/classes/Attachment.yaml)
- Roblox Creator Hub. Controle de rede das assemblies, proxies de colisão, transmissão por região e desempenho. [Network ownership](https://create.roblox.com/docs/physics/network-ownership) · [Colisão](https://create.roblox.com/docs/workspace/collisions) · [Streaming](https://create.roblox.com/docs/workspace/streaming) · [Desempenho](https://create.roblox.com/docs/performance-optimization/design)

## Referências públicas de jogos

| Referência | Evidência pública e aplicação própria |
| --- | --- |
| LCS: EQuest | A imagem promocional coloca o cavalo em primeiro plano diante de uma paisagem de campo com montanhas. Usar o exemplo de enquadramento para avaliar se o nosso cavalo permanece legível sobre o fundo e à distância. [Página pública](https://www.roblox.com/games/75178747054941/LCS-EQuest) |
| Wild Horse Islands | A ilustração promocional mostra cavalo e avatar montado com laço. Usar a leitura imediata do equipamento e da atividade como teste para nossas composições. [Página pública](https://www.roblox.com/games/6989310863/Wild-Horse-Islands) |
| Rival Stars Horse Racing | A página descreve criação com potros e pelagens, treino, corridas e passeios. Usar os contrastes de contexto para exigir legibilidade do nosso cavalo jovem, adulto, equipado e em movimento. [Página da PikPok](https://www.pikpok.com/games/rival-stars-horse-racing/) |

A análise dos jogos se baseia no material promocional consultado. Conformação comparada por múltiplas vistas, trajetórias, transições, timing de animações, colisões e implementação interna seguem sem avaliação.
