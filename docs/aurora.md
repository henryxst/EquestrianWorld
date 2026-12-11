# Aurora · Plano de produção

Aurora é a primeira égua de referência para o jogo e a primeira candidata à fatia de montaria. Ao aprovar o ativo, guardar uma ficha com autoria, origem e licença das referências e da malha, dimensões, frente e escala no Blender e no Studio, versões das ferramentas, inventário de ossos e clipes aprovados.

## 1. Referências e anatomia

- Reunir fotos autorizadas de uma égua adulta em vistas lateral, frontal e traseira, além de detalhes dos cascos. Escolher vídeo de marcha picada que permita distinguir os quatro cascos ao longo de várias passadas. Registrar ângulo, lado, taxa de quadros e condições de gravação. Confirmar raça, medidas, pelagem e marcas antes da ficha final.
- Fixar a altura de cernelha medida ou aprovada e a origem no chão. Conferir proporções de cabeça, pescoço, caixa torácica, dorso, pelve e garupa. Posicionar escápula, ombro, cotovelo, carpo e boleto à frente e quadril, joelho, jarrete e boleto atrás. Conferir aprumos, cascos e apoio do peso de frente e de perfil.
- Aprovar a silhueta em vistas ortográficas e na altura da câmera do jogo antes de investir em texturas.

## 2. Escolha e preparação do modelo base

| Opção | Condição para seguir |
| --- | --- |
| Malha própria com retopologia | Escolha inicial. Permite definir a silhueta e os loops para o rig a partir de referências autorizadas. |
| Malha externa licenciada | Considerar se houver arquivo editável, licença para adaptação e uso no Roblox, proporção de égua adulta e topologia que passe no teste de deformação. Arquivar prova da licença e requisitos de atribuição antes de integrar. |

Avaliar a flexão de ombro, pescoço, carpo, joelho, jarrete e boleto. Corrigir normais, faces degeneradas, interseções e vértices duplicados. Conferir UVs, costuras e distorção com textura quadriculada. Ensaiar materiais de pele, casco, crina, cauda e olhos sob luz neutra. Separar crina e cauda quando isso facilitar seus materiais ou movimentos.

## 3. Rigging e skinning no Blender

1. Criar armature quadrúpede com raiz, pelve, coluna, pescoço, cabeça, cauda e quatro cadeias independentes. Posicionar pivôs nos marcos anatômicos. Revisar eixo local e bone roll antes de espelhar. Nomear ossos de modo estável com lado explícito.
2. Manter rig de controle e ossos deformadores identificáveis. Usar IK nos cascos quando ajudar a manter apoio e FK onde der melhor controle de postura. Verificar pole targets e inversões em poses extremas. Adotar Rigify apenas se o rig de controle resultante atender às necessidades do quadrúpede.
3. Usar pesos automáticos como ponto de partida e pintar manualmente transições críticas de ombro, virilha, pescoço, carpo, jarrete e boleto. Remover influências de membros cruzados, normalizar pesos e cobrir todos os vértices deformáveis. Conferir o limite de influências no importador da versão adotada.
4. Revisar pose neutra, extensão, flexão e apoio unilateral. Inspecionar perda de volume, dobras, interseções e cascos atravessando o chão. Aprovar os extremos antes de animar.

## 4. Marcha picada

1. Anotar por quadro o contato, o início do apoio, a saída e o balanço para cada casco em vários ciclos. Usar vistas complementares quando houver oclusão. Medir duração do ciclo, fases relativas, intervalos entre batidas e proporção de apoio de cada membro.
2. Reproduzir quatro batidas dissociadas com a tendência lateral observada na referência. Ajustar transferência de peso, oscilação de tronco, cabeça e cauda a partir do vídeo. Manter trajetórias independentes dos cascos.
3. Começar com ciclo no lugar e controlar o deslocamento no Roblox. Calibrar a velocidade com o comprimento de passada observado dividido pela duração do ciclo. Verificar deslizamento do casco em apoio em velocidade normal e lenta. Revisar a emenda do loop e as transições entre parada, passo e marcha.
4. Guardar a planilha de contatos e um comparativo sincronizado com a referência. Registrar duração do ciclo e deslocamento observado dos cascos durante o apoio para orientar os ajustes.

## 5. Exportação e importação

- Preservar o `.blend` editável. Numa cópia, exportar malha, materiais e armature deformadora em FBX. Fazer bake de cada clipe nos ossos deformadores e levar os clipes individualmente quando o fluxo de importação exigir. Verificar eixos, escala, pivô no chão e hierarquia na reimportação antes de revisar no Studio.
- Importar a malha pelo Importador 3D do Roblox Studio. Conferir altura, direção da frente, superfície, materiais, hierarquia e influência dos ossos. Importar o clipe sobre a mesma hierarquia e checar se todas as articulações esperadas se movem.
- Ensaiar `AnimationController` com `Animator` para o quadrúpede e reproduzir o movimento a partir de um controlador de teste. Validar reprodução e permissões de assets antes de publicar para o projeto. Manter colisão e ponto de montaria independentes da malha visual.
- Aprovar marcha e escala na trilha plana e em inclinação moderada, com câmera de jogo e dois clientes. Registrar captura das vistas e dos apoios, versões e parâmetros de exportação, IDs aprovados e orçamento observado de geometria e texturas.

A Fase 0 entrega este plano. A seleção das referências e a produção da malha, do rig e dos clipes pertencem à Fase 1.
