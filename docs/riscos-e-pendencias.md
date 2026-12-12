# Riscos, modelo de ameaças e pendências de produção

## Revisão da Fase 19

Navegação, colisões e desempenho em Roblox continuam pendentes. O gravador exclusivo limita operação simultânea entre mapas. Captura da Reserva, áudio e ativos definitivos seguem fechados. [Roteiro](fase19-living-world.md#execução-e-revisão)

## Revisão da Fase 18

O maior risco é a arquitetura de um gravador durável, que serializa a mudança entre Places. Teletransporte real, abertura em Studio e métricas mobile seguem pendentes. [Modelo de segurança e fila de riscos](fase18-validacao.md)

## Revisão da Fase 17

O teste físico em Studio permanece a prioridade para os canais de terreno, travessia, portas, impactos em aparelhos móveis e restauração de lotes. O orçamento de geração gera aviso e exposição de métricas, sem equivalência com FPS medido. Captura espacial e efeitos sonoros continuam atrás de restrições próprias. [Riscos e roteiro](fase17-vale.md#integração-e-riscos)

## Incremento da Fase 16

| Prioridade | Risco atual | Evidência exigida |
| --- | --- | --- |
| P1 | Colisão e sincronização de uma montaria cinemática provisória | Teste de ponte, queda, desmontagem, morte, respawn e dois clientes no roteiro do Studio |
| P1 | Captura espacial e persistência Roblox | Captura QA em memória e ensaio separado em um place de teste autorizado |
| P2 | O gerador pode falhar ao escrever voxels no ambiente local | Use o place limpo. Se houver falha, confirme marcador incompleto e reinicie Play |
| P2 | Lotes e baias físicas têm limite por servidor | Teste capacidade, liberação de vagas e reconstrução do lote após reconexão |
| P2 | Adaptação de câmera e HUD a telas e desempenho | Emulador e dispositivo representativo com captura de FPS, memória e tráfego |

[Detalhes técnicos](fase16-mundo.md) · [Roteiro Studio](teste-studio-fase16.md)

P0 indica perda de dados, duplicação grave, vulnerabilidade crítica ou falha de inicialização. P1 indica bloqueio de um sistema principal. P2 indica função parcial ou impacto recuperável. P3 indica documentação ou melhoria localizada. As classificações se referem a esta auditoria, com escopo remoto. [Auditoria e resultados](auditoria-geral.md)

| Gravidade | Achado ou condição | Evidência e estado |
| --- | --- | --- |
| P1 | Saída durante ação ou concessão podia deixar admissão aberta ou concluir o carregamento após desconexão. | Reproduzido na suíte com operações suspensas. Corrigido em [WorldSession](../src/server/persistence/WorldSession.luau). A ação em curso mantém a semântica de recibo e a concessão concluída é reaproveitada no reingresso. |
| P1 | Uma consulta de confirmação que recebia indisponibilidade temporária apagava a intenção original ainda incerta. | Reproduzido em [InterfaceExperience](../tests/InterfaceExperience.test.luau). Corrigido no controlador, reutilizando o mesmo identificador em novas consultas. |
| P1 | Perfil de teste fica sem novas mutações após 512 ações registradas. O limite sobrevive à restauração. | Testado antes e depois de salvar. Duplicatas continuam sem reaplicar a ação. Aberto para produção. Planejar retenção segura dos recibos antes do piloto de longa duração. |
| P1 | Agregado suporta uma chave e um gravador, com orçamento estimado conservador de 2,7 MB. | Testes Luau cobrem lease, fencing e resposta ambígua em memória. Aberto para produção. Falta validação de orçamento e troca de servidor no DataStore isolado. |
| P1 | Fatia física indisponível sem asset, clipes, validação espacial e Studio. | Montaria, captura espacial e provas de execução continuam fechadas. Resolver pela produção visual após revisão. |
| P2 | Rig funcional sem alguns ossos de detalhe era recusado, mesmo com topologia essencial. | Corrigido em [RigContract](../src/shared/visual/RigContract.luau). Requisitos essenciais continuam ativos. |
| P2 | Manifesto podia apontar clipe equino desconhecido ou apresentar dimensão corporal nula. | Corrigido em [AssetContract](../src/shared/visual/AssetContract.luau), com teste de ambos. |
| P2 | Crescimento dos recibos, ofertas, eventos e históricos pode aumentar custo total de snapshot, contenção e latência. | Alguns históricos têm limites locais. Benchmarks de leitura e snapshots parcializados demonstram crescimento. Levantar orçamento por domínio e política de retenção antes de expandir. |
| P2 | Parte da UI e do fluxo multiplayer depende de replicação, toque, controle, teclado, perda de mensagens e sincronização real. | Projeções e ações testadas em lógica. Executar matriz de dois clientes e dispositivos após abrir o place. |
| P3 | Valores lógicos iniciais da Aurora poderiam ser confundidos com a ficha de produção. | Distinção documentada. [Plano da Aurora](aurora.md) |
| P3 | Inspeção FBX podia gerar cache Python fora de `build/`. | A rotina de fixture agora desativa a escrita de bytecode para seu módulo importado. |

A revisão e os testes executados não identificaram P0 reproduzível. A admissão de runtime, a segurança operacional e a liberação de produção continuam vinculadas aos testes em Studio.

## Limites de confiança do servidor

| Ameaça | Controle e evidência | Risco residual |
| --- | --- | --- |
| Identidade ou propriedade incorreta, dados de terceiro | `PlayerLifecycle` obtém o `UserId` do `Player` conectado. `InterfaceService` filtra por dono e o domínio valida acesso. Testes de envelope e projeção recusam identidade extra e acesso ao cavalo de terceiro. | Confirmar isolamento de projeções e mensagens com dois clientes da engine. |
| Preço, saldo, quantidade ou status controlados pelo cliente | Gateway aceita apenas intenção plana e revisão. `PlayerActions` limita quantidade no piloto e resolve preço, dono, estado, progressão e custos no servidor. Testes rejeitam campos e quantidades inválidos, NaN, infinito e payload fora de limite. | Retestar nas superfícies da engine antes de habilitar comércio, captura e competição conectados. |
| Solicitações repetidas, concorrentes ou atrasadas | Rate limits por jogador e por grupo, idempotência com assinatura e revisão, exclusividade no domínio e fechamento temporário enquanto a confirmação do storage é incerta. A UI preserva consulta idempotente. | Confirmar latência, orçamento e limites reais de concorrência. Definir janela segura para recibos antes de escalar. |
| Duplicação ou perda após falha entre débito, entrega, prêmio e gravação | Identidade, recibos e journals reconciliados no agregado. Testes simulam escrita confirmada sem resposta, cancelamento e premiação parcial, falha antes da compra e retomada de gestação. | O piloto não oferece transação atômica entre chaves ou serviços. Permanecem fechadas as ações que exigem isolamento ainda não verificado. |
| Escrita por servidor ultrapassado ou snapshot inválido | Associar lease, fencing, revisão e validação do agregado. Negar mutações enquanto não houver autorização atual. | Validar budget, bloqueio entre servidores, retomada de lease, relógio e recuperação no DataStore de teste. |
| Montar à distância, dois cavaleiros na mesma entidade, adulteração de velocidade | Sem remote para movimento ou montaria. Reserva lógica exclusiva, atestado físico só pelo servidor e recuperação após interrupções. | A engine precisa medir distância, chão, desmontagem segura, colisão e network ownership antes de abrir um remote limitado de intenção. |
| Recurso externo sem autorização | Manifestos explicitam licença e evidência. Ativos pendentes e fixtures ficam fora do produto publicado. | Conferir licença, aprovação de uso no Roblox e titularidade de IDs por ativo antes de qualquer publicação. |

## Evolução de persistência

1. Reproduzir primeiro o piloto em place isolado e medir bytes por perfil e por mundo, taxa de gravação, tempo de snapshot, falhas de orçamento, contenção e intervalo até a confirmação. Observar os tetos de recibos e históricos antes de admitir sessões longas.
2. Desenhar retenção por revisão e janela de deduplicação. Validar contra versões antigas, perda de confirmação, replay, novo token fora da janela e retomada após expulsão de recibos. Provar que a exclusão não libera uma aplicação já efetuada. Manter os recibos do piloto enquanto a política não for aprovada.
3. Se as medições exigirem fragmentação, separar propriedade por perfil ou haras e índices globais por domínio, preservando a identidade única por cavalo. Definir autoridade e ordem de mutações em venda, captura e parto. Usar estados preparatório, confirmado e compensado para transações entre chaves, com recibo idempotente e reconciliador. O Roblox garante atomicidade da atualização em uma chave. A consistência entre chaves é responsabilidade da aplicação.
4. Preparar migração versionada com cópia do mundo de teste, leitura de versões anteriores, backfill, verificação de invariantes e reversão por revisão conhecida. Só ativar em produção após testar falhas entre passos e obter aprovação. [Persistência atual](persistencia-seguranca.md)

## Fase 20

| Gravidade | Risco | Tratamento atual |
| --- | --- | --- |
| Alta | Perda de autoridade ou divergência de carteiras numa venda entre Places | Mercado experimental restrito à memória local. Aumentar cobertura de perda de lease e executar teste distribuído antes de ampliar |
| Alta | Dinheiro liberado ou debitado duas vezes durante leilão | Rodadas isoladas da economia. Exigir custódia e recuperação idempotente antes de conectar remotes |
| Alta | Resultados públicos ou SEL concedidos por avaliação sem telemetria | Mostra lógica gratuita com dados do servidor. Prêmios e julgamento biomecânico fechados |
| Média | Avaliação do mercado alterada entre revisão do painel e confirmação | Valor precisa coincidir com a cotação do servidor. Venda volta ao painel quando a cotação muda |
| Média | Interação, colisão, navegação, visibilidade e escala dos centros sem confirmação na engine | Roteiro Studio local, teste de dois clientes e avaliação em celular |
| Média | Crescimento do agregado piloto quando aumentam perfis e marcos | No máximo 24 evidências por trilha e jogador. Revisar tamanho e orçamento do DataStore antes de ampliar |

[Procedimentos de teste e classificação](fase20-equestrian-career.md)
