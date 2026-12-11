# Aurora · Plano de produção

Aurora é a égua piloto Mangalarga Marchador adulta, com especialização em marcha picada. A aparência deve preservar anatomia realista e movimento natural. A ficha experimental indica 1,60 m de cernelha, pelagem castanha, crina e cauda longas e pretas. Peso, pedigree, marcas definitivas e medidas do ativo ainda aguardam validação. Ao aprovar o ativo, guardar uma ficha com autoria, origem e licença das referências e da malha, dimensões, frente e escala no Blender e no Studio, versões das ferramentas, inventário de ossos e clipes aprovados.

## 1. Referências e anatomia

- Reunir fotos autorizadas de uma égua adulta em vistas lateral, frontal e traseira, além de detalhes dos cascos. Escolher vídeo de marcha picada que permita distinguir os quatro cascos ao longo de várias passadas. Registrar ângulo, lado, taxa de quadros e condições de gravação. Confirmar raça, medidas, pelagem e marcas antes da ficha final.
- Fixar a altura de cernelha medida ou aprovada e a origem no chão. Conferir proporções de cabeça, pescoço, caixa torácica, dorso, pelve e garupa. Posicionar escápula, ombro, cotovelo, carpo e boleto à frente e quadril, joelho posterior, jarrete e boleto atrás. Conferir aprumos, cascos e apoio do peso de frente e de perfil.
- Aprovar a silhueta em vistas ortográficas e na altura da câmera do jogo antes de investir em texturas.

## 2. Escolha e preparação do modelo base

| Opção | Condição para seguir |
| --- | --- |
| Modelo licenciado com rig e animações | Primeira opção. Inspecionar a compatibilidade anatômica, deformação, rig, marcha, recuperação das ações e permissões. |
| Modelo licenciado com rig | Preservar o rig e mapear ossos. Planejar os clipes que faltam. |
| Modelo licenciado sem rig | Preferir quando a malha for adequada à deformação e a licença autorizar alterações. |
| Modelo produzido por IA | Verificar origem, termos comerciais, direitos de adaptação e consistência anatômica, especialmente membros e cascos. |
| Modelagem manual | Escolher se as opções anteriores não atenderem à licença ou à qualidade demonstrável. Retopologizar com referências autorizadas. |

Guardar a licença e os arquivos originais. Em malha mais densa, testar redução preservando silhueta, rig, UVs e skinning. Avaliar a flexão de ombro, pescoço, carpo, joelho, jarrete e boleto. Corrigir normais, faces degeneradas, interseções e vértices duplicados. Conferir UVs, costuras e distorção com textura quadriculada. Ensaiar materiais de pele, casco, crina, cauda e olhos sob luz neutra. Separar crina e cauda quando isso facilitar seus materiais ou movimentos.

## 3. Rigging e skinning no Blender

1. Criar armature quadrúpede com raiz, pelve, coluna, pescoço, cabeça, cauda e quatro cadeias independentes. Posicionar pivôs nos marcos anatômicos. Revisar eixo local e bone roll antes de espelhar. Nomear ossos de modo estável com lado explícito.
2. Manter rig de controle e ossos deformadores identificáveis. Usar IK nos cascos quando ajudar a manter apoio e FK onde der melhor controle de postura. Verificar pole targets e inversões em poses extremas. Adotar Rigify apenas se o rig de controle resultante atender às necessidades do quadrúpede.
3. Usar pesos automáticos como ponto de partida e pintar manualmente transições críticas de ombro, virilha, pescoço, carpo, jarrete e boleto. Remover influências de membros cruzados, normalizar pesos e cobrir todos os vértices deformáveis. Conferir até quatro influências por vértice na especificação Roblox e validar na versão do importador adotada.
4. Revisar pose neutra, extensão, flexão e apoio unilateral. Inspecionar perda de volume, dobras, interseções e cascos atravessando o chão. Aprovar os extremos antes de animar.

## 4. Marcha picada

1. Anotar por quadro o contato, o início do apoio, a saída e o balanço para cada casco em vários ciclos. Usar vistas complementares quando houver oclusão. Medir duração do ciclo, fases relativas, intervalos entre batidas e proporção de apoio de cada membro.
2. Reproduzir quatro batidas dissociadas e medir o apoio lateral e diagonal na referência. Tratar a predominância lateral como observação mensurável da picada. Ajustar transferência de peso, oscilação de tronco, cabeça e cauda a partir do vídeo. Manter trajetórias independentes dos cascos.
3. Começar com ciclo no lugar e controlar o deslocamento no Roblox. Calibrar a velocidade com o comprimento de passada observado dividido pela duração do ciclo. Verificar deslizamento do casco em apoio em velocidade normal e lenta. Revisar a emenda do loop e as transições entre parada, passo e marcha.
4. Guardar a planilha de contatos e um comparativo sincronizado com a referência. Registrar duração do ciclo e deslocamento observado dos cascos durante o apoio para orientar os ajustes.

## 5. Exportação e importação

- Preservar o `.blend` editável. Numa cópia, exportar malha, materiais e armature deformadora em FBX. Fazer bake de cada clipe nos ossos deformadores e levar os clipes individualmente quando o fluxo de importação exigir. Verificar eixos, escala, pivô no chão e hierarquia na reimportação antes de revisar no Studio.
- Importar a malha pelo Importador 3D do Roblox Studio. Conferir altura, direção da frente, superfície, materiais, hierarquia e influência dos ossos. Importar o clipe sobre a mesma hierarquia e checar se todas as articulações esperadas se movem.
- Ensaiar `AnimationController` com `Animator` para o quadrúpede e reproduzir o movimento a partir de um controlador de teste. Validar reprodução e permissões de assets antes de publicar para o projeto. Manter colisão e ponto de montaria independentes da malha visual.
- Aprovar marcha e escala na trilha plana e em inclinação moderada, com câmera de jogo e dois clientes. Registrar captura das vistas e dos apoios, versões e parâmetros de exportação, IDs aprovados e orçamento observado de geometria e texturas.

## 6. Montaria, aceitação e recuperação

Importe primeiro a malha e os clipes piloto de repouso, passo, marcha picada, parada, montaria e desmontagem. Depois da revisão dos clipes piloto, siga as ações e andamentos definidos no catálogo. Use `AnimationController` e `Animator`, parte raiz e colisores simples. Ajuste os pontos do assento, da sela, dos estribos, das rédeas e de aproximação e saída antes de ensaiar com avatar R15. Verifique autorização, confiança, distância e exclusividade com dois clientes e confirme uma saída desobstruída dos dois lados.

Se a marcha deslizar, confira o passo medido, o tempo do ciclo e o movimento físico antes de retocar as chaves. Se houver coluna ou membro invertido, compare rest pose, bone roll e pole targets e refaça o bake na cópia. Se o clipe se deslocar no tempo, compare quadros inicial e final e os FPS. Se o ponto da sela desaparecer na importação, recrie o attachment a partir do mapa e compare sua orientação antes de avançar. Reabra os portões afetados e registre a nova evidência. [Pipeline, catálogo, erros e critérios](pipeline-3d.md) · [Rig e montaria](contratos-3d.md)

O cadastro inicial do piloto usa valores lógicos de jogo. A ficha física e a pelagem de produção dependem de referências autorizadas. O manifesto da Aurora permanece pendente. A ficha individual, a aquisição ou modelagem, o rig real, o skinning, a gravação autorizada, os clipes, a importação e a montaria são etapas de produção sujeitas a revisão.

A [revisão experimental V2](aurora-v2.md) preserva a V1 e registra por que a geração V2 não passou pelo portão de anatomia.
