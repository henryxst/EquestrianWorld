# Continuidade do desenvolvimento remoto

## Fase 19 · Mundo vivo

O incremento deriva do PR #19. Home, Market e Wild têm builds locais. A Reserva é de observação, e salário e estoque seguem o escritor exclusivo. [Entrega e validação](docs/fase19-living-world.md)

## Fase 18 · Universo e experiência do jogador

O incremento nasce do PR #18. Os sete mapas têm projetos Rojo e os dois pilotos têm artefatos locais. Use Home e Market primeiro separadamente em memória. O handoff durável de teste exige Experience isolada, IDs reais e autorização. O agregado conserva autoridade exclusiva entre mapas. [Entrega e matriz](docs/fase18-multiplace-premium.md) · [Riscos e execução física](docs/fase18-validacao.md)

## Fase 17 · Evolução visual

A branch `dev/fase17-evolucao-visual` deriva do PR #17. A regressão remota aprovou 352 testes, 15 suítes, cinco simulações, análise Luau e o build do novo place. Preserve a sequência de revisão antes de integrar. Aplique primeiro o roteiro de Play em memória, depois dois clientes, emulador e ambiente de teste condicionado à autorização existente. A produção definitiva da Aurora continua à parte. [Auditoria e roteiro](docs/fase17-vale.md) · [Planta e ativos](docs/fase17-visual.md)

## Fase 16 · Vale dos Marchadores

A branch `dev/fase16-mundo-jogavel` parte da fundação consolidada. O place Rojo gera o cenário durante Play no Studio. A integração usa os domínios anteriores e o piloto em memória, com montaria provisória e captura experimental atrás de configuração. A validação remota aprovou 335 testes em 14 suítes, cinco simulações, Luau LSP, build e sourcemap Rojo e o fixture FBX sintético. A próxima revisão é a sessão física sequencial, seguida pelos testes de dois clientes e mobile. [Entrega e matriz](docs/fase16-mundo.md) · [Roteiro Windows](docs/teste-studio-fase16.md)

## Estado atual

Os PRs #1–#14 foram integrados em `main` com commits de merge. A integração da árvore auditada termina em `8bac576ad3698275175c3eaecf1e31aa6a78d3f4`. A tag `v0.1.0-remote-foundation` é a referência do pacote final, incluindo este registro. A árvore de sistemas, testes e configurações permaneceu igual à versão auditada.

A branch `backup/v0.1.0-auditoria` conserva o commit auditado `a8f22e991ae17bb83cd84f3faad48c624d2bb211`. O estado original de `main` era `742d8c2e70c863b200dfad5211cb5b0d5a39b799`. Para inspecionar ou recuperar a versão auditada em isolamento, faça `git fetch origin` e `git switch -c recuperacao/v0.1.0 origin/backup/v0.1.0-auditoria`. Se houver necessidade de desfazer uma mudança em `main`, prepare um PR de reversão em vez de reescrever a história. [Auditoria](docs/auditoria-geral.md) · [Guia Windows](docs/primeira-execucao.md)

A auditoria corrigiu fechamento de sessão durante ações ou concessão, preservação de recibo na UI após uma resposta temporária, aceitação de rigs menores com anatomia essencial e validação dos manifestos equinos. Montaria física, captura espacial, comércio bilateral e competição pelo cliente continuam fechados no piloto. [Riscos e evidências](docs/riscos-e-pendencias.md) · [Matriz de requisitos](docs/matriz-requisitos.md)

## Registro de testes da Etapa 15

- 317 testes aprovados em 13 suítes. Foram reexecutados os 311 anteriores, adicionados seis casos e ampliadas duas simulações no teste integral.
- Cinco simulações avulsas, análise estática Luau, LSP 1.70.1 com tipos Roblox, compilação de 85 arquivos Luau, build e sourcemap Rojo 7.7.1, links e diff aprovados.
- Blender 4.3.2 headless reproduziu o fixture FBX e o inspetor. A cobertura mediu 6.126/6.188 linhas instrumentadas de 36 módulos `src` carregados nas suítes. [Versões, limites e reprodução](docs/auditoria-geral.md)

## Registro de testes da Etapa 14

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · treze suítes | 284 regressões e 27 casos novos, 311 aprovados. Inclui validação de manifestos, compatibilidade e mapeamento de rig, catálogos sem IDs, fase e dissociação, transições, ocupação, desmontagem e recuperação, aparência, crescimento e integração. |
| Cinco simulações existentes | Captura, competições, economia, propriedades e treinamento concluídas com código de saída zero. |
| Cobertura por linha instrumentada | AssetContract 95/98, AnimationCatalog 36/39, RigContract 63/63, Footfall 108/109, GaitState 69/70, Presentation 52/52 e MountState 124/125. |
| Luau estático e Rojo | `luau-analyze` passou nos módulos puros, testes e scripts. Luau LSP 1.70.1 analisou todo `src` com tipos Roblox. `luau-compile` passou em 84 arquivos. Rojo 7.7.1 gerou o place e o sourcemap. |
| Blender 4.3.2 headless | Fixture sintético circular via FBX preservou 135 vértices, 45 triângulos, 46 ossos, 23 attachments e ação nos quadros 1–24. A diferença máxima de dimensão foi 0,00000018 m. A dobra foi de 0,5 rad antes e depois, com deslocamento máximo de vértice de 0,30097987 m antes e 0,30097991 m depois. O hash do original se manteve. |
| Inspetor Blender | Abriu a cópia em modo de inspeção e registrou o manifesto de fixture. Dois ensaios negativos recusaram arquivo ausente e falta de licença. |
| Documentação e diff | Links relativos e espaços no diff verificados. |

Arquivos de build, testes, relatórios e fixtures são gerados em `build/` e ficam fora do place versionado. Os comandos de reprodução e as fontes consultadas estão no [pipeline 3D](docs/pipeline-3d.md). [Decisões verificadas](LEARNINGS.md)

## Pendências e sequência

O ambiente remoto executou Luau, validou estaticamente as APIs Roblox e repetiu o ensaio sintético no Blender. Windows, Roblox Studio, DataStore real, UIs em dispositivo, importação da égua, montagem real e desempenho em multiplayer permanecem pendentes. Após autorização para a próxima fase, selecionar o modelo licenciado da Aurora, validar primeiro a sessão em memória no Studio e preparar a fatia de baia, piquete e trilha. [Windows e Studio](docs/primeira-execucao.md) · [Plano de produção](docs/plano-producao-visual.md)

## Continuidade da Fase 20

Branch `dev/fase20-equestrian-career-economy` sobre o PR #20. Consulte o [relatório da Fase 20](docs/fase20-equestrian-career.md) para os quatro Places, a planta, comandos e roteiro de validação. A janela local de inscrição abre no começo da sessão. Dois clientes e proximidade ao balcão fazem parte do teste.

Carreira vai no mesmo snapshot do perfil. Adicionar evidência de progresso exige um identificador confirmado pelo domínio. O mercado em memória reutiliza o serviço existente. Mantenha publicação, modalidades biomecânicas e operações distribuídas sob os [sinalizadores](docs/feature-flags.md).

## Hotfix P0 · Primeiro teste no Studio

A V2 usa o projeto `WORLD_HOME`. O hotfix corrige as matrizes enviadas ao terreno antes de o bootstrap publicar os remotes e registra as falhas originais no Output do servidor. O ensaio físico da V2 e a confirmação da procedência do componente externo dependem do reteste. [Diagnóstico e roteiro](docs/hotfix-p0-studio.md)

A pilha física posterior confirmou uma falha anterior à escrita em `ReadVoxelChannels`. A revisão 23.1 mantém o nome da V2 e corrige a leitura dos canais. Confira o SHA do artefato ao retestar. [Diagnóstico de 23.1](docs/hotfix-p0-studio-23-1.md)

## Interface e rede de destinos

A Mochila, o Plantel e o Mapa compartilham grades com detalhe responsivo. O Vale integra compra territorial à administração de melhorias existente. Os cinco destinos autorizados e os atributos para uma Experience de teste estão no [guia](docs/interface-territorio-cinco-mapas.md). O build local conserva a persistência em memória.

## Ensaio privado do assento

A [pista de montaria](docs/ensaio-montaria-horse.md) usa o GLB enviado pelo usuário, via importação local no Studio. Os ossos do dorso orientam o assento e o ensaio fica separado dos Places jogáveis. O Play físico precisa ser confirmado antes de avançar.

## Fase 3 · Animação local do Horse

O [ensaio de animação](docs/ensaio-animacoes-horse.md) usa idle leve e as amostras do clipe original Horse_walk. Gere o place privado com o exportador e o GLB fornecido. A aprovação visual e a troca de estados com dois clientes seguem pendentes.

## Fase 4 · Andamentos do Horse

O [roteiro de teste](docs/ensaio-andamentos-horse.md) lista os limites de velocidade e as variações locais de abordagem dos cascos. Somente o passo veio no GLB enviado. O Place da pista preserva o ensaio anterior e espera revisão visual no Studio.
