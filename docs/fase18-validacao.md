# Segurança, orçamento, riscos e testes da Fase 18

## Modelo de segurança

| Risco | Proteção e condição de validação |
| --- | --- |
| Conceder saldo, alterar preço ou fabricar lote pelo cliente | Intenção carrega ID, revisão e referência sintática. O servidor lê preço do catálogo, saldo do domínio e proprietário do agregado. Gateway aplica limite global e econômico |
| Duplicar compra, obra ou cavalo | A sessão serializa mutações e registra recibos. O estado publicado permanece bloqueado durante viagens. O bilhete vincula usuário, origem, destino, prazo e animais |
| Gravação por servidor anterior | Lease com fencing, prova de revisão e atualização condicional. Teste de lease expirado reprova a gravação de uma compra aplicada em memória |
| Falsificar viagem por TeleportData | O payload é apenas um ponteiro. Origem e Experience vêm de `GetJoinData`, e a chegada exige bilhete pendente no DataStore. Sem bilhete válido, os recursos não são recebidos no mapa errado |
| Violar limites ou bloquear estrada | Catálogo de forma chanfrada e corredor central, tamanho e rotação, colisão local e proximidade impostas pelo servidor. Porta privada opera conforme papel e ocupação |
| Mutação durante indisponibilidade | O gateway bloqueia ações quando a autoridade está em preparação ou ausente. O lock não transfere escritura. Visitas a terrenos existentes ocorrem na região compartilhada |
| Publicar ou habilitar atividades de risco | PlaceIds vazios por padrão, modo em memória, armazenamento com nome de teste e acesso a servidores reservados. Captura, comércio bilateral e premiação sensível continuam fechados |

[Guia Roblox de segurança entre cliente e servidor](https://create.roblox.com/docs/scripting/security/client-server-boundary)

## Orçamento

Rojo mantém streaming. O renderizador reutiliza materiais e peças procedurais, e cada job monta apenas um cenário. A previsão é de 1.500 instâncias para o Vale e 680 para o Centro Comercial. Esses números são metas de catálogo, não medições. O mundo mantém o orçamento da vegetação da Fase 17. São seis parcelas com até 24 peças por proprietário e 12 papéis por parcela. A prévia da ficha cria um único modelo local sob demanda. O relógio do HUD atualiza em intervalo de dois segundos e o ambiente preserva os limites de partículas da Fase 17. FPS, memória, tráfego e latência mobile precisam de dispositivos e Studio reais. Metas de revisão são 30 FPS em mobile e 60 FPS em PC.

## Riscos e bloqueios

- **P1 · Autoridade global exclusiva.** Bloqueia operação simultânea durável em Home e Market e handoff quando mais de um jogador estiver ativo na origem. O piloto sinaliza indisponibilidade. A evolução precisa de autoridades independentes e reconciliação entre elas.
- **P1 · Falha de transporte após entrega.** O servidor de origem terá encerrado seu gravador. Um novo job da origem após a expiração recupera a viagem. Viajante que entrar no mapa incorreto precisa voltar ao mapa coerente com o registro.
- **P1 · Engine e ambiente de teste.** PlaceIds, servidor reservado, compatibilidade de `ReservedServerId`, cotas reais, reconnect e cenas no Studio continuam pendentes. Nada foi publicado.
- **P2 · Construção e escala.** Colisão em situações físicas e aderência entre infraestrutura visual e capacidade lógica de cada instalação exigem mais validação. A distribuição territorial proposta para mapas maiores continua configurada como meta.
- **P2 · Experiência do jogador.** Foco, toque, abertura do construtor fora do Caderno, contraste e legibilidade precisam de sessões PC e móvel. O modo rolagem do painel evita depender de área livre em tela grande.
- **P2 · Conteúdo.** Catálogo de cabelo, roupas, acessórios, equipe física, clima sazonal e instalações especializadas completas estão preparados apenas em parte. A produção definitiva da Aurora permanece suspensa.

## Procedimento físico

1. Abra o Vale em Play local. Crie uma aparência, abra mapa e território, chegue a uma parcela e compre. Construa uma baia, ajuste material, mova e teste remoção. Confirme que não é possível ocupar corredor e que a porteira respeita papel.
2. Rode com dois clientes no mesmo Vale. Dispute um lote, confira saldo e resolva o convite a outro jogador. Desconecte um dono sem fechar o job e confirme que vizinhos ainda veem suas peças.
3. Abra o Centro Comercial separadamente. Revise os seis estabelecimentos e a estação. Faça compra de alimento ou equipamento em mais de uma janela de horário. Confirme a resposta de loja errada e o estado de estoque.
4. Com autorização publicada de teste, faça ida e volta com e sem cavalos. Teste falha de despacho, desconexão, bilhete expirado, servidor antigo e corrida de reconexão. Compare saldo, plantel, inventário, terreno e construções na mesma namespace de teste.
5. Repita em PC e mobile. Registre Output, capturas, perfil gráfico, memória, FPS e tráfego. Documente a versão do Roblox e a configuração de cada Place sem incluir segredos.

## Reprodução remota

`scripts/verify.py` roda o piloto padrão, os testes, análise Luau, LSP, compilação, simulações e o fixture Blender opcional. `scripts/build-places.py` confere build XML, marcador de mapa e sourcemap de cada Place. A planta usa o exportador Luau e o renderizador Python com Matplotlib. Os resultados locais ficam em `build/audit` e `build/places`. [Execução Windows](fase18-multiplace-premium.md#execução)

| Verificação | Resultado remoto |
| --- | --- |
| Luau 0.749 | 376 testes em 16 suítes, com 352 preservados e 24 novos |
| Cobertura instrumentada | 6.829/6.895 linhas em 52 módulos carregados. Adaptadores Roblox fora da CLI não entram nessa medida |
| Análise estática e compilação | Luau Analyze e Luau LSP 1.70.1 com tipos Roblox. 121 arquivos Luau compilados |
| Simulações | As cinco simulações anteriores passaram. A suíte da Fase 18 simulou lease, partida, chegada, retorno e recuperação sob o mesmo agregado |
| Build | Rojo 7.7.1 aprovou o piloto, os sete builds independentes e seus sourcemaps. O sourcemap padrão mapeou 91 scripts Roblox |
| Documentação e Blender | 36 documentos conferidos para links relativos. Diff sem erros. Blender 4.3.2 concluiu o ensaio FBX sintético |
| Ambiente | 33 comandos do verificador terminaram com código zero. Roblox Studio e dispositivos móveis não foram executados |

SHA-256 do [Vale](../artifacts/EquestrianWorld-Home-Fase18.rbxl) `7ab1bfd9c2c3bcb4d55b4c14548701eea53aa6580f8ffa765bfa58a66c02e1b1` e do [Centro Comercial](../artifacts/EquestrianWorld-Market-Fase18.rbxl) `efc4da489b245291ee5a0a83b26e95aae34cb4a4bf023d4795c426edf18d903c`.
