# Aprendizados verificados

## Etapa 14

- O fixture em Blender 4.3.2 preservou os quadros 1–24 e a mesma rotação ao reimportar com `anim_offset=0`. No primeiro ensaio a ação foi deslocada, e comparar a deformação por quadro absoluto acusou divergência. Verificar intervalos de ações antes de comparar poses e deslocamento por quadro. O resultado vale para o preset e o teste descritos. [Pipeline 3D](docs/pipeline-3d.md)
- Os identificadores de casco usam o primeiro caractere para o lado e o segundo para membro anterior ou posterior. Um par lateral tem o mesmo lado; um par anterior ou posterior tem o mesmo tipo de membro. A comparação automatizada de dois padrões sintéticos expôs a classificação invertida durante o desenvolvimento. [Testes de contratos 3D](tests/VisualContracts.test.luau)
- Um FBX circular comprova compatibilidade técnica com o Blender que o reimportou. A deformação visual da Aurora, o tratamento dos marcadores pelo importador Roblox e a cinemática da montaria exigem evidências próprias. [Portões de aprovação](docs/pipeline-3d.md#portões-de-aprovação)

## Etapa 15

- A saída durante uma operação suspensa deve revogar a admissão imediatamente. O resultado da operação em curso e o registro de concessão continuam sob o agregado e seus recibos. Os testes reproduziram as corridas com corrotinas, inclusive saída durante a concessão. [Cenários de persistência](tests/WorldPersistence.test.luau)
- A resposta de indisponibilidade a uma nova consulta não resolve a situação da solicitação original cujo retorno se perdeu. Conservar a intenção e o identificador até a resposta conclusiva. [Cenários de interface](tests/InterfaceExperience.test.luau)
- Confirmamos que a 513ª ação nova do perfil é recusada, inclusive após a restauração. O mesmo recibo anterior ainda é reconhecido sem aplicar uma nova mutação. A retenção exige preservar essa propriedade. [Limites de persistência](docs/riscos-e-pendencias.md)
- O conjunto de referência de 46 ossos é reproduzível no fixture. Um rig recebido pode omitir detalhes previstos e manter a cadeia semântica essencial e os pontos de attachments. [Auditoria de assets](docs/matriz-requisitos.md)

## Aurora V2 experimental

- Em 11 de dezembro de 2026, a escultura reproduziu cavaleiro e arreios da imagem mesmo com exclusão escrita no prompt. O render do GLB confirma que a foto fornecida dominou a composição. Uma futura referência de geração deve mostrar somente a égua, parada e com os quatro cascos visíveis.
- Blender 4.3.2 neste ambiente não suporta OpenImageDenoise. O render em Cycles CPU com denoise desligado permitiu registrar as vistas reais. A medição do arquivo e a orientação conferida nas vistas são evidência separada da altura anatômica.
- A operação apresentada como escultura de 8 Cubes com imagem fornecida foi seguida por queda observada de 19 no saldo. Tratar o saldo e a descrição como evidências distintas e confirmar o custo total antes de uma futura geração. [Relatório Aurora V2](docs/aurora-v2.md)

## Aurora · revisão local

- A inspeção de conectividade no Blender confirmou que cavalo, cavaleiro e arreios pertenciam ao maior componente da V2. Usar a V1 nua como doadora evitou que a remoção do cavaleiro exigisse inventar a anatomia encoberta. A transferência local da garupa da V2 e as restrições de topologia ficaram documentadas no [relatório da revisão](docs/aurora-revisao.md).
- Rasterizar as coordenadas da superfície no UV permitiu pintar olhos, focinho e cauda sem remapear a pelagem inteira. Propagar cores de borda por três texels limita vazamentos em regiões modificadas do atlas. A inspeção do GLB reimportado foi a evidência de preservação da cor e rugosidade.
