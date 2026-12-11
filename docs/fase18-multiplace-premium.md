# Fase 18 · Universo, propriedades e experiência do jogador

A implementação deriva de `dabe2861070d92188671f6e74222419354048444`, cabeça do PR #18. A auditoria repetiu os 352 testes em 15 suítes, as cinco simulações, a análise estática, a compilação de 108 arquivos Luau, o build Rojo e o ensaio FBX. A referência `backup/fase18-base-fase17` aponta para esse commit. O piloto da Fase 17 continua acessível pelo projeto Rojo original e pelos artefatos anteriores. [PR #18](https://github.com/henryxst/EquestrianWorld/pull/18) · [Auditoria da Fase 17](fase17-vale.md)

## Entregáveis

- [Vale dos Marchadores](../artifacts/EquestrianWorld-Home-Fase18.rbxl) e [Centro Comercial](../artifacts/EquestrianWorld-Market-Fase18.rbxl), builds independentes para Play local.
- [Planta técnica](../artifacts/Universo-Fase18-planta.png), gerada dos mesmos dados Luau usados no jogo.
- [Multi-place, catálogo, persistência e viagens](multi-place-architecture.md).
- [Região, propriedades e construção](player-owned-world.md).
- [Interface, componentes, mobile e referências](ui-design-standard.md).
- [Segurança, desempenho e riscos](fase18-validacao.md).

Os cinco destinos especializados têm catálogos, projetos Rojo e plataformas de revisão. As atividades de cada um aguardam as fases previstas. O destino exibido no mapa do universo vem da projeção do servidor. A disponibilidade de viagem exige uma configuração autorizada.

## Matriz de estado

| Entrega | Estado | Evidência e limites |
| --- | --- | --- |
| Registro dos sete mapas e configurações | Testada remotamente | IDs lógicos, requisitos, orçamento, clima, entrada, saída e validação de PlaceId. Builds verificados separadamente |
| WORLD_HOME | Implementada | Preserva cenário, terreno, vegetação, clima e trilhas da Fase 17. Seis novas parcelas de propriedade compartilhada na região piloto |
| WORLD_MARKET | Implementada | Comércio, imobiliária, catálogo de construção, farmácia e estação com os mesmos domínios. As lojas permanecem abertas nas três faixas de horário |
| Competição, reprodução, selvagem, treinamento e exposições | Planejada | Estrutura de configuração e build aprovada remotamente. Atividades e cenários especializados seguem pendentes |
| Propriedades e compras | Testada remotamente | Lotes com ID permanente, compra, expansão contígua, permissões, persistência, recibos e reconstrução |
| Construção | Testada remotamente | Catálogo, prévia, colocação, rotação, movimento, remoção, acabamento, limites e corredor protegido. A engine ainda precisa validar colisões e interação com portas |
| Persistência compartilhada e autoridade regional | Testada remotamente | Um agregado transacional com lease, fencing e sessão exclusiva. Autoridade compartilhada simultânea entre vários jobs está bloqueada |
| Viagens e cavalos | Testada remotamente | Bilhete persistente, lock local, despacho Roblox condicionado a autorização e recebimento idempotente. Simulações testaram ida, volta, expiração e retomada. Transporte real está bloqueado até configurar e autorizar o ambiente de teste |
| Menu, personagem, HUD e mobile | Implementada | Navegação, seleção por presets, viewport, HUD ambiental e de montaria e controles dependentes do contexto. Testes físicos e de resolução pendentes |
| Inventário, plantel, ficha, saúde e genética | Testada remotamente | Projeções e serviços anteriores preservados. A lista passou a filtrar por localização e a ficha prepara transporte e usa prévia local quando disponível |
| Mapas territorial e do universo | Implementada | Território deriva do gerador, parcelas reais e posições de interesse. Universo mostra local atual, disponibilidade e preparação de viagens |
| Perfis de qualidade, acessibilidade e configurações | Testada remotamente | Quatro perfis e modo automático, com teto Roblox. Controles nativos fornecem teclado, mouse e toque. Sensibilidade personalizada e mapeamento de teclas ficam pendentes |
| Modelos definitivos, contratação, áudio licenciado e atividades sensíveis | Bloqueada | Dependem de assets autorizados, fases posteriores ou validação Roblox. Comércio bilateral e premiações pelo cliente seguem desabilitados |

Nenhuma linha foi validada fisicamente ou aprovada em Roblox Studio nesta entrega.

## Execução

Em PowerShell, com Git, Luau e Rojo instalados, use:

```powershell
git clone https://github.com/henryxst/EquestrianWorld.git
Set-Location EquestrianWorld
git switch --track origin/dev/fase18-multiplace-premium-experience
Get-Command rojo, luau
py -3 scripts/build-places.py
luau tests/Phase18Universe.test.luau
```

Abra `build/places/home.rbxlx` ou `build/places/market.rbxlx` no Studio e clique **Play**. O cenário é montado no início do servidor. Os builds padrão rodam em memória isolada por processo. Abra o piloto anterior via `rojo build default.project.json -o build/Piloto.rbxlx`. A conexão durável usa um universo de teste distinto e o procedimento da [arquitetura multi-place](multi-place-architecture.md).

## Aceitação integrada

| Passos do briefing | Validação remota | Pendência física |
| --- | --- | --- |
| 1–4 · Menu, personagem, região e entrada | Contratos de rota, perfil e seleção, builds do Vale e menu integrado | Conferir primeira entrada, carregamento e prévia do avatar |
| 5–10 · Consultar, visitar, comprar, colocar baia e rever propriedade | Parcela, preço autoritativo, concorrência, recibo, corredor e reconstrução testados | Confirmar visita, prompt, prévia, rotação, porta e rejeição visual no servidor |
| 11–12 · Plantel e inventário | Suítes anteriores, filtros de localização e projeções executados | Conferir foco, pesquisa, ficha e ações no celular |
| 13–17 · Destino, transporte, compra e retorno | Simulação do bilhete, ida e volta sob o mesmo agregado e teste de localização equina. Economia e lojas 24 h testadas | Validar TeleportService, falha de despacho, reembarque e loja no universo de teste |
| 18–22 · Recursos, salvamento, saída e restauração | Simulação de patrimônio, posição lógica, propriedade persistente e fencing | Repetir com orçamento real do DataStore, reconexão e novos jobs |
