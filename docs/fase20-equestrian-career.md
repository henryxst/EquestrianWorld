# Fase 20 · Carreira equestre

A auditoria partiu de [PR #20](https://github.com/henryxst/EquestrianWorld/pull/20), commit `f0bd8ddf3963c64124d37a20ca0626668b31d369`. Nessa referência, o Codex reexecutou 395 testes, seis simuladores, análise estática e os sete builds independentes. A base continha os nove commits incrementais sobre `main` e o PR #20 estava sem conflito. A referência `backup/fase20-base` fixa o SHA auditado.

## Entrega

- A carreira registra até 24 marcos por trilha e jogador. Parto e treino exigem ações concluídas pelos serviços existentes. Compras de itens, obras e terrenos registram categorias ou bens distintos. A mostra registra resultados válidos. Repetir o mesmo marco após restauro conserva a contagem. A projeção privada apresenta o progresso e os totais financeiros já calculados para o haras.
- O mercado de cavalos tem um piloto opcional em memória no Centro Comercial. O servidor fixa o preço pela avaliação vigente, verifica proximidade, confirma o preço mostrado ao jogador e reutiliza o recibo e a transferência existentes. O canal distribuído permanece fechado. A oferta inicial de potro continua disponível pelas regras anteriores.
- A mostra local morfológica, opcional em memória, conecta inscrições, retirada, avaliação e histórico ao domínio de competições. O servidor usa variáveis lógicas do cavalo e entradas neutras para a observação física. O piloto exige duas inscrições, taxa zero e prêmio zero. A janela de inscrição dura aproximadamente dois minutos e o resultado é calculado cerca de 160 segundos após o início do servidor.
- O catálogo de lances ordena propostas por revisão, incremento e horário no servidor. É um módulo isolado com testes, sem custódia, liquidação ou rota de rede. [Contrato e riscos](auction-system.md)
- Os centros reutilizam arquitetura rural, relógio, geração de perfil e painéis. Cada Place abre separadamente em Studio e usa estado local. A experiência principal mantém os serviços de clima, mundo vivo, inventário, captura lógica, criação, treinamento, economia e propriedades anteriores. [Política de ativação](feature-flags.md)

## Places e evidência técnica

| Place | Artefato | Conteúdo |
| --- | --- | --- |
| `WORLD_BREEDING` | [Centro de Reprodução](../artifacts/EquestrianWorld-breeding-Fase20.rbxl) | Arquivo genealógico, atendimento, maternidade e acesso ao painel de reprodução. O haras ainda precisa cumprir os requisitos de instalação do domínio |
| `WORLD_TRAINING` | [Centro de Treinamento](../artifacts/EquestrianWorld-training-Fase20.rbxl) | Recepção, arena, área de apoio, montaria provisória e painel de sessões. Controles, posição e trajetos exigem revisão física |
| `WORLD_COMPETITION` | [Parque de Competições](../artifacts/EquestrianWorld-competition-Fase20.rbxl) | Secretaria, baias temporárias, arena e mostra lógica opcionais |
| `WORLD_EXHIBITION` | [Parque de Exposições](../artifacts/EquestrianWorld-exhibition-Fase20.rbxl) | Pavilhão, área reservada para leilões e painel de carreira |

A [planta técnica dos quatro centros](../artifacts/Fase20-centros-planta-tecnica.png) usa as coordenadas dos módulos que geram os cenários. As construções usam primitivas próprias e materiais nativos Roblox. Nenhum recurso externo foi incorporado.

## Fontes e decisões

| Fonte e licença de uso | Aplicação |
| --- | --- |
| Regulamentos, padrão racial e material da ABCCMM, FEI e NBHA. Textos públicos protegidos, consultados como referência. [Fontes e decisões esportivas](competicoes-eventos.md) | Manter categorias e critérios de marcha, morfologia, resistência e provas funcionais distintos. A mostra desta fase usa parâmetros de jogo |
| UC Davis VGL, literatura científica e referência veterinária. Consulta sem reprodução de material protegido. [Genética da pelagem](https://vgl.ucdavis.edu/resources/horse-coat-color) · [Ciclo, gestação e crescimento](genetica-reproducao.md) · [Manejo social de cavalos](https://www.merckvetmanual.com/behavior/normal-social-behavior-and-behavioral-problems-of-domestic-animals/social-behavior-of-horses) | Manter alelos de pelagem separados de atributos de treino. Crescimento e duração das fases continuam simplificados para jogabilidade |
| Catálogo e calendário Keeneland. Conteúdo proprietário consultado como referência. [Keeneland Sales](https://www.keeneland.com/sales) | Separar catálogo, sessão e encerramento. As regras de custódia e pagamento virtual dependem de um contrato próprio |
| LCS: EQuest, Wild Horse Islands, Farming Simulator e Red Dead Redemption 2. Conteúdo proprietário de terceiros, consultado como referência visual e de produto. [LCS](https://www.roblox.com/games/75178747054941/LCS-EQuest) · [Wild Horse Islands](https://www.roblox.com/games/6989310863/Wild-Horse-Islands) · [Farming Simulator](https://www.farming-simulator.com/) · [Red Dead Redemption 2](https://www.rockstargames.com/reddeadredemption2) | Escalas e objetivos distintos entre criação, exploração, manejo e economia do haras. Cenários e interfaces usam elementos do próprio projeto |
| Referências públicas Roblox Creator Hub. Documentação consultada, sem redistribuição de código ou assets. [Fronteira cliente-servidor](https://create.roblox.com/docs/scripting/security/client-server-boundary) · [DataStore](https://create.roblox.com/docs/cloud-services/data-stores) | Validar preço, identidade, revisão e proximidade no servidor. Preservar o gravador autorizado e exigir testes isolados para operações distribuídas |

## Testes e simulações

| Verificação | Resultado remoto |
| --- | --- |
| Suítes | 407 testes em 18 suítes, incluindo 12 novos |
| Ferramentas Luau | 136 fontes compiladas. Luau 0.749, Luau Analyze e Luau Language Server 1.70.1 aprovados |
| Cobertura | 7.185 de 7.259 linhas em 60 módulos de `src/`, pela união LCOV das suítes. Adaptadores da engine exigem teste no Studio |
| Rojo | Rojo 7.7.1. Projeto padrão e sete projetos independentes com builds e sourcemaps. 101 scripts no sourcemap padrão |
| Blender | Blender 4.3.2 reproduziu em headless o ensaio FBX sintético das fases anteriores. Aurora e marcha dependem da produção e inspeção física |
| Documentação | Links relativos conferidos em 42 documentos. `git diff --check` aprovado |

Sete simuladores executados. [Simulador da Fase 20](../scripts/simulate-career.luau) cobre A, B, C, D, G e J com os domínios do projeto e portas simuladas para relógio e engine. Complete a leitura das evidências assim:

| Cenário | Evidência |
| --- | --- |
| A · Criador | Gestação restaurada, nascimento idempotente, reserva liberada e marco único |
| B · Competidor | Dois classificados, histórico por cavalo e zero SEL de premiação |
| C · Venda | Recibo reusado, único proprietário após restauro e saldo consistente |
| D · Leilão | Lance concorrente com revisão antiga rejeitado. Encerramento retorna proposta vencedora |
| E · Falha no parto | [Suíte de reprodução](../tests/Breeding.test.luau). Falhas antes e depois do registro preservam o plano do potro |
| F · Falha na venda | [Suíte econômica](../tests/Economy.test.luau). Pagamento e transferência rejeitados preservam saldo até nova tentativa |
| G · Captura | Uma reserva e uma aquisição lógica |
| H · Haras automatizado | [Simulador de mundo vivo](../scripts/simulate-living-world.luau). Contrato, salário, tarefas e restauração |
| I · Economia | [Simulador de economia](../scripts/simulate-economy.luau). Vendas, taxas, revenda repetida e recursos |
| J · Viagem | Ticket restaurado e recebido uma vez. Cenário usa IDs de fixture sem vínculo com Places publicados |

## Revisão no Studio

1. Abra os quatro `.rbxl` usando **File > Open**. Em **Play** confirme o spawn, os prompts, o Output e o painel específico de cada centro. No centro de treinamento, verifique portão, posicionamento do cavalo, aproximação e percurso. No de reprodução, monte instalações em uma propriedade de teste e confirme gestação, reserva e recuperação.
2. Para a mostra, em ambiente isolado, defina o atributo booleano `EquestrianLocalShow` no DataModel antes de iniciar **Server & Clients** com dois clientes. Aproxime cada um do balcão, selecione um cavalo e inscreva-o. Valide retirada, desconexão, ausência de pagamento e resultado. Faça um segundo ensaio com um cliente só e verifique cancelamento.
3. Gere `market.rbxlx` com o comando abaixo. Com `EquestrianLocalHorseMarket` habilitado, faça uma venda de teste com dois clientes na Casa de Cavalos. Verifique confirmação de preço e saldo, tentativa concorrente, dono final, reabertura de UI, recusa fora da loja e ausência de montarias órfãs.
4. Confira escala, acessibilidade, legibilidade e desempenho no emulador de toque e num dispositivo móvel. O fluxo real de TeleportService e DataStore depende de Experience de teste com autorização. [Preparação de ambientes](multi-place-architecture.md)

```powershell
git switch dev/fase20-equestrian-career-economy
py -3 scripts/build-places.py
luau tests/Phase20Career.test.luau
luau scripts/simulate-career.luau
luau scripts/export-specialty-layout.luau | Out-File -Encoding utf8 build/centros.tsv
py -3 scripts/render-specialty-layout.py build/centros.tsv build/centros.png
```

A geração da planta usa Matplotlib. Para a suíte completa e ferramentas, siga [Primeira execução](primeira-execucao.md).

## Limites

Testes físicos, integração real entre Places e desempenho ainda aguardam Studio. O modo em memória das quatro especialidades inicia com patrimônio de teste independente. As áreas especializadas não estão disponíveis por viagem. Ficam pendentes afixo selecionável, conquistas personalizadas, hospedagem de terceiros, produção comercial de alimentos, treino de desempenho por funcionários, negociação direta e serviços entre jogadores. O cuidado programado de descanso segue ativo conforme a Fase 19. O parque de exposições oferece espaço e acesso à carreira, com catálogo público e circuito de exibição pendentes. Riscos e estados por requisito constam da [matriz](matriz-requisitos.md#fase-20) e do [relatório de riscos](riscos-e-pendencias.md#fase-20).
