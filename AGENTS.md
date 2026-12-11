# Instruções para Equestrian World

## Produto e fonte oficial

- Use `henryxst/EquestrianWorld` como fonte oficial. Abra PR incremental para a branch que contém sua dependência ainda em revisão. Consolide em `main` somente após autorização e verificação atualizada da cadeia.
- Siga o prompt mestre do produto conforme disponibilizado pelo mantenedor. Até incorporar a versão integral, use [GDD](docs/gdd.md), [direção artística](docs/direcao-artistica.md) e [roadmap](docs/roadmap.md) como registro das decisões do briefing da Fase 0. Registre hipóteses que ainda exigem validação.
- Preserve a identidade do jogo. Priorize comportamento equino, exploração, doma, cuidado, criação com genética, administração de haras e cooperação. Use referências de gênero sem copiar modelos, mapas, personagens, interfaces, áudio, texto ou código de terceiros.
- Use cavalos realistas na entrega visual. Protótipos técnicos de colisão ou escala podem usar formas simples e devem ficar identificados como temporários. Registre autoria, fonte, licença e permissão dos recursos usados no jogo.

## Desenvolvimento remoto

- Siga a sequência do [roadmap remoto](docs/roadmap.md) e atualize [HANDOFF.md](HANDOFF.md) com resultados e pendências a cada incremento.
- Priorize módulos de domínio e aplicação executáveis em Luau puro. Coloque APIs Roblox nos adaptadores e trate execução e aprovação visual no Studio como etapas próprias.
- Enquanto durar esta fase, o fluxo usa Codex Web e GitHub. Mantenha importação, animações publicadas e integração local com Blender e Studio como dependências futuras.

## Roblox e Luau

- Use Luau e `--!strict` em novos scripts e módulos. Mantenha os pontos de entrada curtos, módulos com dependências explícitas e mudanças pequenas o suficiente para validar em Studio.
- Mantenha autoridade sobre propriedade, montaria, inventário, progressão e persistência no servidor. Trate dados replicados como públicos. O cliente envia intenções e cuida de entrada, câmera, interface e apresentação.
- Para novos remotes, valide tipo e faixa, números finitos, permissão, estado, proximidade e frequência no servidor conforme a ação. Garanta a reserva atômica de uma montaria e limpe sessões em morte, saída ou destruição da entidade.
- Proponha o contrato e os cenários de teste antes de adicionar sistemas de rede ou persistência. Use ambiente de teste e esquema versionado quando houver DataStore.
- Mantenha o mapeamento Rojo explícito. Adicione ferramentas e dependências quando houver uma necessidade validada. Registre a versão usada para reproduzir builds.

## Git e validação

- Leia o estado do checkout e das refs antes de editar ou publicar. Preserve arquivos e commits de terceiros, inclusive alterações que aparecerem durante a tarefa. Trabalhe em branch dedicada e solicite revisão por PR. Faça merge em `main` somente com aprovação.
- Execute as verificações disponíveis e registre versões, comandos, resultados reais e pendências. Diferencie build Rojo, execução Luau de módulos puros, teste no Studio e validação de arte no Blender.
- Use o [plano da Aurora](docs/aurora.md) para revisar anatomia, skinning, movimentos dos quatro cascos e importação antes de expandir a produção de cavalos.

- A [auditoria](docs/auditoria-geral.md) registra a linha de base de integração. Use o [roteiro do Studio](docs/primeira-execucao.md) e o [plano da fatia física](docs/plano-producao-visual.md) após a revisão.
