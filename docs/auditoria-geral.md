# Auditoria geral da Etapa 15

A versão auditada parte de `6d3ca21`, no PR #13. A lógica está pronta para testes de integração no Studio. A fatia física, o multiplayer real e a publicação continuam condicionados a execução na engine e à produção da Aurora. [Matriz de requisitos](matriz-requisitos.md) · [Riscos](riscos-e-pendencias.md) · [Primeira execução no Windows](primeira-execucao.md)

## Repositório, arquitetura e sequência de consolidação

| PR | Base publicada | Cabeça auditada |
| --- | --- | --- |
| [#1 Fundação](https://github.com/henryxst/EquestrianWorld/pull/1) | `main` | `882d744` |
| [#2 Núcleo](https://github.com/henryxst/EquestrianWorld/pull/2) | `main` | `9d05cd1` |
| [#3 Inventário](https://github.com/henryxst/EquestrianWorld/pull/3) | `dev/nucleo-cavalos` | `5f651d8` |
| [#4 Cuidados](https://github.com/henryxst/EquestrianWorld/pull/4) | `dev/inventario-equipamentos` | `88b1234` |
| [#5 Genética](https://github.com/henryxst/EquestrianWorld/pull/5) | `dev/saude-e-cuidados` | `430243e` |
| [#6 Treinamento](https://github.com/henryxst/EquestrianWorld/pull/6) | `dev/genetica-reproducao` | `1281a59` |
| [#7 Economia](https://github.com/henryxst/EquestrianWorld/pull/7) | `dev/treinamento-progressao` | `72bf955` |
| [#8 Captura](https://github.com/henryxst/EquestrianWorld/pull/8) | `dev/economia-comercio` | `a538c12` |
| [#9 Haras](https://github.com/henryxst/EquestrianWorld/pull/9) | `dev/captura-domesticacao` | `70cab7b` |
| [#10 Competições](https://github.com/henryxst/EquestrianWorld/pull/10) | `dev/haras-propriedades` | `de3028a` |
| [#11 Interface](https://github.com/henryxst/EquestrianWorld/pull/11) | `dev/competicoes-eventos` | `79ca504` |
| [#12 Persistência](https://github.com/henryxst/EquestrianWorld/pull/12) | `dev/interfaces-experiencia` | `e230faa` |
| [#13 Contratos 3D](https://github.com/henryxst/EquestrianWorld/pull/13) | `dev/persistencia-seguranca` | `6d3ca21` |

Na consulta, os 13 PRs estavam abertos em rascunho. `main` estava em `742d8c2`, e cada cabeça incluía a anterior. O PR #2 também inclui a fundação embora aponte para `main`. `git merge-base --is-ancestor` e `git merge-tree --write-tree <base> <head>` confirmaram a relação e uma árvore sem conflitos para cada par consultado. A simulação gera árvores e não altera refs. A verificação dos imports encontrou **60 arquivos-fonte Roblox, 142 relações estáticas e zero ciclos**. Um ponto de entrada inicia serviços e sessão, e outro inicia a UI. O registro de cavalos, inventário, economia e snapshots conservam autoridades separadas no mesmo servidor. Serviços nativos usam a sessão em memória por padrão e dependem da engine para observar bootstrap, erro, encerramento e replicação.

Após autorização, atualizar refs e confirmar base e cabeça de cada PR. Revisar os PRs na ordem #1 a #13 e depois o incremental de auditoria. Para consolidar a cadeia preservando commits e branches, usar commits de merge aprovados e conferir a comparação antes de mudar um PR de base para `main`. Depois de cada integração autorizada, revalidar ancestralidade, diff e testes do próximo PR. Se `main` divergir do commit esperado, simular novamente e resolver com uma alteração revisável. Evitar squash, rebase e exclusão de branches nessa sequência.

## Resultados reproduzidos

| Verificação | Resultado observado |
| --- | --- |
| Base `6d3ca21` antes das mudanças | 311 testes e 5 simulações passaram, 84 Luau compilados. |
| Auditoria em Luau CLI 0.749 | 317 testes em 13 suítes, incluindo 6 novos. A simulação integral existente foi ampliada, mantendo suas duas variantes. |
| Cinco simulações | Captura, competição, economia, propriedades e treinamento concluídas com código de saída 0. |
| Análise | `luau-analyze` aprovou fontes puras, testes e scripts. LSP 1.70.1, com definições Roblox e sourcemap, validou todo `src`. A mensagem do cliente sobre registro do watcher durante análise CLI não impediu a verificação. |
| Compilação e build | 85 arquivos Luau compilados. Rojo 7.7.1 gerou place e sourcemap com 58 ModuleScripts, um Script e um LocalScript, sem ferramentas ou fixtures dentro do place. |
| Blender 4.3.2 em modo headless | FBX circular com 135 vértices, 45 triângulos, 46 ossos, 23 attachments e ação nos quadros 1–24. Desvio dimensional máximo de 0,00000018 m, rotação de 0,5 rad em ambas as cenas, original preservado. O inspetor auditou a cena em modo somente leitura. |
| Documentação e Git | Links relativos e diff Git verificados. Ancestralidade e conflitos dos 13 PRs checados. |

Cobertura de linha instrumentada, unida entre suítes, foi **6.126/6.188** em 36 módulos de `src` carregados. Valores por módulo auditado incluem WorldSchema 99/99, WorldSession 201/204, WorldSnapshots 41/43, RemoteGateway 61/63, InterfaceController 206/208, AssetContract 101/104, RigContract 68/68, AnimationCatalog 36/39, Footfall 108/109, GaitState 69/70, Presentation 52/52 e MountState 124/125. Adaptadores nativos exigem Studio e análise estática não conta como cobertura de execução.

Execute [verify.py](../scripts/verify.py) com os argumentos da [primeira execução](primeira-execucao.md). O verificador registra os comandos e os códigos de saída e produz logs individuais, cobertura de linhas em `coverage.out`, `resultados.json`, build e sourcemap em `build/audit`. A Etapa 15 usa automação local sem credenciais. GitHub Actions é uma extensão possível quando houver autorização para política, instalação verificável das ferramentas, limites e cache. Nenhum workflow foi ativado.

## Exercício integral

O cenário principal de [PersistenceIntegration](../tests/PersistenceIntegration.test.luau) admite perfis e concede haras no driver de teste usando o domínio real. Carteiras, cavalos iniciais e preparativos de arena partem da fixture determinística. Testa aquisição por captura, compra de feno, estoque, alimentação, remoção e reinstalação da sela, treino, concepção, reserva, restauração da gestação com genoma fixo, parto idempotente, idade de recém-nascido, competição, premiação, venda, expansão, salvamento, saída e reentrada em três sessões. Confere estado final do cavalo, proprietário, inventário, XP, origem, crescimento e resultados. O segundo cenário injeta uma falha antes de concluir a compra e perda da resposta de gravação, restaura e confirma que débito e transferência ocorreram uma vez.

Ações reais expostas são cuidados, equipamento, loja de itens, estoque e melhorias do próprio haras, alocação, reprodução e treino de chão. O cenário bruto também exerce operações de domínio sem entrada pública, como captura, mercado equino e premiação. Ele usa relógio, RNG, identificadores, telemetria e armazenamento controlados para ser reproduzível.

## Desempenho de lógica pura

`luau scripts/benchmark-world.luau` mede a mediana de nove execuções após aquecimento em três tamanhos. A amostra usa snapshots reais de registro, inventário, propriedade, reprodução, saúde, economia e competição. Os bytes são a estimativa conservadora do validador. A amostra omite partes do envelope completo, itens privados de sessão e históricos de produção. Os tempos retratam Luau CLI neste computador e variam entre execuções.

| Perfis | Cavalos | Unidades de feno adicionadas | Eventos | Bytes estimados | Snapshot ms | Validação ms | Painéis e agenda ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 3 | 4 | 0 | 3 | 40.036 | 0,015 | 0,100 | 0,174 |
| 12 | 22 | 90 | 12 | 179.902 | 0,104 | 0,437 | 0,862 |
| 30 | 85 | 540 | 30 | 602.425 | 0,259 | 1,440 | 3,220 |

A medição não estabelece capacidade de usuários ou FPS. Rastrear volume de transações e custo real de cada `UpdateAsync` no lugar isolado antes de definir capacidade do piloto. A consulta de painéis repete agregações por dono e o agregado cresce com o número de jogadores. Medir esses custos em runtime antes de introduzir cache ou fragmentação.

## Ferramentas, licenças e assets

Não há dependência de execução de terceiros vendorizada no Git, modelos, áudio, texturas ou place binário rastreados. Os fixtures Luau e Blender são sintéticos e seus artefatos ficam em `build/`. O jogo usa serviços e tipos de Roblox e a documentação cita materiais públicos de terceiros como referência. As distribuições auditadas incluem Luau 0.749 (MIT), Rojo 7.7.1 (MPL-2.0), Luau LSP 1.70.1 (MIT) e Blender 4.3.2 (GPL). As definições de API são usadas no verificador local e não copiadas para o repositório. O projeto não traz arquivo de licença raiz. A licença do código e as permissões dos futuros assets são decisões do titular antes de redistribuir. [Luau](https://raw.githubusercontent.com/luau-lang/luau/0.749/LICENSE.txt) · [Rojo](https://raw.githubusercontent.com/rojo-rbx/rojo/v7.7.1/LICENSE.txt) · [Luau LSP](https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.70.1/LICENSE.md) · [Blender](https://raw.githubusercontent.com/blender/blender/v4.3.2/COPYING)

## Prontidão por área

| Área | Estado na auditoria |
| --- | --- |
| Lógica | Domínio testado, incluindo consistência e recuperação simulada. |
| Integração | Fluxo lógico por serviços demonstrado. Gateways parciais e runtime Roblox pendente. |
| Persistência | Piloto exercitado em memória. Teste de DataStore e escalabilidade pendentes. |
| Segurança | Guardas defensivas e autoridade verificadas por teste lógico. Validação na engine pendente. |
| Interface | Projeções, confirmações, erros e carregamento testados em Luau. Validação visual e de controles pendente. |
| Assets 3D | Contratos e fixture técnico validados. Aurora, mapa, clipes e materiais aguardam produção. |
| Montaria | Reserva e recuperação testadas. Implementação física bloqueada. |
| Multiplayer | Concorrência lógica simulada. Replicação, network ownership, latência e carga real pendentes. |
| Testes no Studio | Place buildado e roteiro pronto para uso. |
| Publicação | Pendente de produção, validação no Studio, revisão e autorização. |
