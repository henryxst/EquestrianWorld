# Plano de produção visual após a auditoria

O trabalho começa após a aprovação desta auditoria. A primeira fatia usa a Aurora, uma baia, um piquete e uma trilha curta. Aproveitar os limites da direção artística para testar silhueta, iluminação de campo e leitura de equipamento. [Direção artística](direcao-artistica.md) · [Procedimento técnico](pipeline-3d.md)

| Fase | Trabalho | Dependência e aprovação |
| --- | --- | --- |
| A · Selecionar o modelo | Avaliar um ativo licenciado com rig e clipes, depois com rig, sem rig, gerado com licença verificável ou modelado manualmente. | Ficha de origem, direitos de uso comercial, adaptação e distribuição no Roblox, arquivos editáveis e seleção aprovada. |
| B · Anatomia, materiais e topologia | Conferir vistas, premissas raciais e de idade, volumes, aprumos, silhueta, UVs e aspecto de pele, crina, casco e olhos. | A e referências reais autorizadas. Preservar original. Aprovar comparação de topologia e aparência antes/depois da redução. |
| C · Rig e skinning | Mapear papéis, ossos deformadores, controles, quatro cadeias, pontos do cavaleiro e equipamentos. Pintar pesos e revisar poses extremas. | B. Aceite por amplitude, deformação, estabilidade, pesos e compatibilidade. Um rig licenciado pode preservar seus nomes e ossos opcionais. |
| D · Animações e marcha picada | Produzir repouso, passo, marcha picada, galope, parada, montaria e desmontagem. Comparar pista e vídeo, casco a casco, com cortes e fases medidos. | C e vídeos com autorização. Aprovar dissociação, cadência, postura, transições e deslizamento medido no cenário quando disponível. |
| E · Exportar e importar | Exportar armature, bake, malha e materiais. Reimportar em Blender e em place isolado. | C e D. Conferir dimensões, eixos, hierarquia, pesos, attachments e reprodução de clipes com permissão. |
| F · Montaria e movimento | Acoplar avatar e cavalo, validar proximidade, autoridade do servidor, colisão, direção, terreno, telemetria e saída segura. | E. Dois clientes devem confirmar exclusividade, recuperação após desconexão, morte/respawn, inclinação e saída obstruída. |
| G · Cenário mínimo | Posicionar baia, piquete, trilha curta, pontos de alimentação e retorno ao haras. | B, E e F. Percurso completo com alimentação, montaria, passo, picada, galope, desmontagem, UI e salvamento de teste. |
| H · Ligações físicas | Integrar equipamentos visíveis, cuidados, treino, presença na captura, propriedades e provas. | G. Negar ações fora de alcance e eventos sem estado/autoridade. Testar ciclo de vida e proteção do salvamento em place isolado. |
| I · Conteúdo e mapa | Expandir regiões, instalações, cavalos e áudio com evidências e licenças por ativo. | H. Validar protótipos com streaming, navegabilidade e coerência antes de aumentar escala. |
| J · Multiplayer e desempenho | Validar pressão com dois e vários clientes, perdas, reconexão, dispositivos móveis e saturação. | G para iniciar a medição, H e I para a bateria final. Usar limites de quadros, memória, rede, física e capacidade medidos com ativos reais. |

## Materiais a fornecer ou aprovar

- Referências licenciadas de uma égua Mangalarga Marchador adulta, com fotos laterais, frontais, traseiras e dos membros e cascos. Informar medidas, pelagem e marcas somente quando houver aprovação ou registro.
- Vídeos autorizados de marcha picada e passo, de preferência com câmera lateral estável e vistas complementares. Preservar FPS, timestamps, lado, piso, calibração e oclusões. Se disponível, acrescentar galope, parada e transições.
- Pacote do candidato com arquivo editável `.blend` ou equivalente, FBX de origem quando disponível, malha, armature, ações, UVs, materiais, texturas, documentação do rig, versão, autoria, licença e atribuição.
- Referências de sela, manta, cabeçada e cavaleiro com autorização, avatares alvo e condições de montagem. Para o cenário, referências de baia, piquete e trilha, mapa de escala e materiais próprios ou licenciados.
- Para validação posterior, acesso autorizado ao place isolado, informação sobre titularidade dos assets Roblox e lista de dispositivos usados no benchmark. As fichas devem conter os arquivos de origem e evidências de cada aprovação, com IDs somente após importação e publicação autorizadas.
