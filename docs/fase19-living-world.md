# Fase 19 · Mundo vivo

A revisão parte do PR #19, commit `e8e5760f2ac8e00fc458cd15826b4dd59c726870`. Foram reexecutados 376 testes em 16 suítes, cinco simulações, análise Luau e LSP, 121 compilações e os sete projetos Rojo. A auditoria encontrou três destinos que os prompts podiam pedir ao servidor mas o cliente ignorava. O adaptador agora aceita navegação autorizada para Haras, Território e Mapa do Universo. A persistência continua sob o gravador exclusivo da Fase 18. [Base e riscos anteriores](fase18-multiplace-premium.md)

## Entregáveis

- [Vale dos Marchadores](../artifacts/EquestrianWorld-home-Fase19.rbxl), [Centro Comercial](../artifacts/EquestrianWorld-market-Fase19.rbxl) e [Reserva Selvagem](../artifacts/EquestrianWorld-wild-Fase19.rbxl).
- [Linha do tempo técnica](../artifacts/Fase19-rotina-tecnica.png), desenhada das saídas reais do simulador Luau.
- [Calendário, NPCs, navegação, comportamento e fontes](living-world-architecture.md) e [funcionários, folha, automação e segurança](employee-system.md).

## Estado dos requisitos

| Requisito | Estado | Evidência e limite |
| --- | --- | --- |
| Calendário, estações e simulação por relevância | Testada remotamente | Um dia por hora real, três níveis com histerese, progressões biológicas anteriores preservadas |
| NPCs com identidade e rotinas | Testada remotamente | 21 identidades estáveis, incluindo 18 vendedores em três turnos, dois moradores do Vale e uma guia na Reserva |
| Navegação e atividades | Implementada | Caminhada, abrigo, descanso e organização, com pathfinding perto do jogador e espera após bloqueio. Animação procedural provisória e diálogos limitados ao contexto dos prompts |
| Comércio 24 h | Testada remotamente | Preço, estoque e saldo permanecem no mesmo domínio. O ponto fixo de atendimento existe mesmo quando o ator visual está longe ou obstruído |
| Contratos, salários e tarefas | Testada remotamente | Sete funções piloto, quatro contratos por haras, turnos, demissão, folha em SEL e registro de tarefa |
| Recuperação offline e concorrência | Testada remotamente | Janela corrente, checkpoint persistente por haras e atividade, rejeição após expiração do lease |
| Cavalos domésticos | Testada remotamente | Fome, sede, energia, confiança, observação social e resposta a clima. Trajetos provisórios curtos, sem controlar montaria ativa ou criar doenças |
| Reserva e manadas | Testada remotamente | Duas manadas com três cavalos cada. Relevo de seed 1834 sobre a topologia-base, sem vila e lotes. Afastamento, fuga e reagrupamento testados em Luau |
| Fauna, vegetação e eventos ambientais | Implementada | Três aves procedurais, vento da engine e sinalizadores para tempestade e neblina. Qualidade visual e comportamento físico pendentes |
| Interfaces | Implementada | Central de Funcionários, Agenda, Diário e avisos privados. Layout PC/mobile precisa de revisão no Studio |
| Captura espacial, áudio licenciado e atividades especializadas | Bloqueada | Reserva de observação em Play local. Catálogo de áudio segue vazio. A autorização distribuída e o ambiente de teste da Fase 18 permanecem requisitos para viagens |
| Desempenho e multiplayer físico | Planejada | Orçamentos configurados. Métricas na engine, em dois clientes e em dispositivo móvel ainda precisam de coleta |

Nenhuma linha foi validada fisicamente ou aprovada no Roblox Studio.

## Execução e revisão

Com a branch `dev/fase19-living-world-intelligence` selecionada e as ferramentas no PATH, execute:

```powershell
py -3 scripts/build-places.py
luau tests/Phase19Living.test.luau
luau scripts/simulate-living-world.luau
```

Abra o place do Vale e clique **Play**. Contrate um tratador no Caderno, deposite feno e mantenha o cavalo alocado a uma instalação. Consulte a Agenda e o Diário quando houver necessidade e uma janela de trabalho. Para ver o funcionário em cena, adquira um lote. Abra o Centro Comercial em outro Play e confira manutenção do atendimento durante a troca de turno e a chuva. Abra a Reserva localmente, use os pontos de observação e teste aproximação lenta, corrida e retirada. Os três places locais usam memória independente.

Em dois clientes, confira isolamento de avisos, mudança de relevância, caminhos bloqueados, movimentação das manadas e disponibilidade do balcão. A persistência real exige uma Experience isolada e autorizada. Registre Output, versão da engine, dispositivo, memória, tráfego e FPS. Metas de revisão permanecem 60 FPS em PC e 30 FPS em mobile. [Ambiente de teste durável](multi-place-architecture.md#habilitação-de-teste)

O simulador reporta nove cenários, de um dia completo à perda de autoridade após falha. Rode `luau scripts/simulate-living-world.luau > build/rotina.tsv` e `python scripts/render-living-world.py build/rotina.tsv build/rotina.png` para reproduzir a prévia. Matplotlib serve só para a imagem técnica. Resultados completos ficam em `build/audit` e `build/places`.

## Resultados remotos

| Verificação | Resultado |
| --- | --- |
| Testes | 395 aprovados em 17 suítes, com 376 anteriores preservados e 19 novos |
| Cobertura | 7.043 de 7.117 linhas instrumentadas em 56 módulos carregados. Adaptadores físicos do Roblox ficam fora dessa medida |
| Simulação | Seis scripts aprovados, incluindo os nove cenários A–I do simulador de mundo vivo |
| Análise e compilação | Luau 0.749, Luau Analyze, Luau LSP 1.70.1 com tipos Roblox e 129 fontes compiladas |
| Rojo | Projeto padrão e sete projetos independentes aprovados com sourcemaps. 97 módulos mapeados no projeto padrão |
| Blender e Git | Blender 4.3.2 concluiu o FBX sintético. Links relativos e diff conferidos |
| Studio | Execução física, dois clientes, navegação em cena, orçamento de partida e desempenho ainda pendentes |
