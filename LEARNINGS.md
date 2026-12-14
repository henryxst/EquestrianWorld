# Aprendizados verificados

## Fase 19 · Aprendizados verificados

- O checkpoint persistente por haras e tarefa impede que um segundo contrato repita o consumo na mesma janela depois de uma restauração.
- A auditoria encontrou que o adaptador cliente descartava três rotas válidas usadas por prompts da Fase 18.
- Tempo visual, período de folha e progresso biológico precisam de escalas independentes. [Resultados](docs/fase19-living-world.md)

## Fase 18 · Aprendizados verificados

- O mesmo lease que evita sobrescrita permite transferir o agregado, mas não sustenta mercados e regiões atuando simultaneamente com a estratégia atual. A simulação exercitou entrega, fencing, retorno e recuperação.
- O preço decidido no mesmo domínio que grava a escritura manteve um único débito na disputa, sem usar uma transação fictícia entre chaves DataStore.
- A referência Roblox atual recomenda um GUID em `ReservedServerId`. O bilhete autoritativo continua no agregado, independentemente dos metadados de teletransporte. [Arquitetura](docs/multi-place-architecture.md)

## Fase 17 · Aprendizados verificados

- Inspecionar a rede no plano e testar coordenadas de cruzamento encontrou caminhos que terminavam em cercas ou passavam sobre a base de uma construção. A suíte agora valida toda a cadeia, incluindo as passagens da pista e da pastagem.
- Um mapa analítico e um voxel não têm a mesma representação. O teste de água rasa verifica que as frações de solo e líquido cabem no mesmo voxel. A validação física do adaptador aguarda Studio.
- Selecionar candidatos pelo ranking da seed remove o viés direcional criado pelo limite de vegetação aplicado durante a varredura da grade. O limite de sombras desconta tronco e copa separadamente. [Evidências](docs/fase17-vale.md)

## Fase 16 · Aprendizados verificados

- Amostrar toda a base dos lotes e da pista detectou sobreposição do lago que passava no ponto central. As regressões agora percorrem as bases e a largura da ponte.
- Os pontos das rotas são compartilhados por segmentos consecutivos. Congelar uma tabela duas vezes interrompe o módulo no Luau e hoje a construção evita a segunda chamada.
- O contrato do piloto precisa tolerar identidades sintéticas do Studio sem enfraquecer o domínio de produção. A conversão reversível foi exercitada em Luau e é exclusiva da sessão em memória. [Evidências](docs/fase16-mundo.md)

## Etapa 14

- O fixture em Blender 4.3.2 preservou os quadros 1–24 e a mesma rotação ao reimportar com `anim_offset=0`. No primeiro ensaio a ação foi deslocada, e comparar a deformação por quadro absoluto acusou divergência. Verificar intervalos de ações antes de comparar poses e deslocamento por quadro. O resultado vale para o preset e o teste descritos. [Pipeline 3D](docs/pipeline-3d.md)
- Os identificadores de casco usam o primeiro caractere para o lado e o segundo para membro anterior ou posterior. Um par lateral tem o mesmo lado; um par anterior ou posterior tem o mesmo tipo de membro. A comparação automatizada de dois padrões sintéticos expôs a classificação invertida durante o desenvolvimento. [Testes de contratos 3D](tests/VisualContracts.test.luau)
- Um FBX circular comprova compatibilidade técnica com o Blender que o reimportou. A deformação visual da Aurora, o tratamento dos marcadores pelo importador Roblox e a cinemática da montaria exigem evidências próprias. [Portões de aprovação](docs/pipeline-3d.md#portões-de-aprovação)

## Etapa 15

- A saída durante uma operação suspensa deve revogar a admissão imediatamente. O resultado da operação em curso e o registro de concessão continuam sob o agregado e seus recibos. Os testes reproduziram as corridas com corrotinas, inclusive saída durante a concessão. [Cenários de persistência](tests/WorldPersistence.test.luau)
- A resposta de indisponibilidade a uma nova consulta não resolve a situação da solicitação original cujo retorno se perdeu. Conservar a intenção e o identificador até a resposta conclusiva. [Cenários de interface](tests/InterfaceExperience.test.luau)
- Confirmamos que a 513ª ação nova do perfil é recusada, inclusive após a restauração. O mesmo recibo anterior ainda é reconhecido sem aplicar uma nova mutação. A retenção exige preservar essa propriedade. [Limites de persistência](docs/riscos-e-pendencias.md)
- O conjunto de referência de 46 ossos é reproduzível no fixture. Um rig recebido pode omitir detalhes previstos e manter a cadeia semântica essencial e os pontos de attachments. [Auditoria de assets](docs/matriz-requisitos.md)

## Fase 20

- Uma revisão no gateway protege o pedido, enquanto um identificador do domínio protege o marco de carreira após a restauração. Os dois controles atuam em escopos diferentes.
- Cotação autoritativa e confirmação do valor exibido evitam aplicar uma avaliação atualizada sem consentimento. O valor vindo da interface funciona como precondição.
- O catálogo esportivo oferece classificação, elegibilidade e histórico em lógica pura. A mostra local reusa esses serviços com taxa zero e requer evidência física para qualquer ampliação.
- A planta dos centros usa o módulo carregado pelo gerador. O exportador permite achar conflitos de espaço antes de abrir os Places no Studio.

## Fase 23.1 · Contrato da leitura de terreno

O Output do Studio registrou `ipairs` recebendo um `Vector3` no loop sobre o retorno de `ReadVoxelChannels`. A escrita de voxels já tinha testes. A leitura preventiva antes da escrita era executada só pelo adaptador da engine e ficou fora deles. O consumidor agora extrai apenas `SolidOccupancy` e `LiquidOccupancy` e verifica o tamanho das matrizes a partir da região solicitada. A regressão Luau usa um vetor nativo como metadado, reproduz a falha do loop antigo e verifica que sólidos, água e respostas incompletas mantêm a proteção contra sobrescrita. O nome da chave do vetor na sessão original ainda depende de uma captura do retorno real. [Relatório da Fase 23.1](docs/hotfix-p0-studio-23-1.md)

## Cinco destinos e interface

A rede visível usa a mesma lista autorizada que o catálogo e a configuração do servidor. Assim, builds experimentais continuam abrindo localmente sem virar destinos de viagem. A regressão de bilhetes percorre os cinco Places lógicos, restaura a localização do cavalo e confirma qual destino pode adquirir a autoridade de gravação. O ensaio não mede a execução de TeleportService.
