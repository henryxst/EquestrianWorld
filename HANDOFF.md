# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 14 segue em `dev/contratos-3d-animacao`, com base em `e230faa` de `dev/persistencia-seguranca`. A revisão é incremental sobre a Etapa 13. [PR #12, base da Etapa 14](https://github.com/henryxst/EquestrianWorld/pull/12)

A entrega define manifestos versionados, rig semântico, catálogo de animações, análise de marcha, projeção de aparência e reserva de montaria autoritativa. O servidor lê os dados existentes de cavalo, crescimento, saúde, equipamento e contexto. A aba Aparência representa o estado autorizado. O adaptador espacial de montaria permanece desabilitado. A Aurora é o piloto de uma égua Mangalarga Marchador adulta de marcha picada, com manifesto pendente. [Contratos 3D](docs/contratos-3d.md) · [Plano da Aurora](docs/aurora.md)

A configuração padrão continua em memória. A Etapa 13 manteve DataStore isolado no Studio, um gravador com lease/fencing e admissão restrita no gateway. Suas regressões foram reexecutadas. [Persistência, ameaças e recuperação](docs/persistencia-seguranca.md)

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

O Blender real ainda precisa de referências autorizadas, seleção do ativo, anatomia, rig e skinning da Aurora, medição da marcha, bake e comparativo visual. O Studio precisa do Importador 3D, validação de rig, clipes, permissões, colisões, streaming, replicação da montaria, desmontagem segura, disputa entre dois clientes e benchmark móvel. O Codex Web executou lógica e validação estática de Roblox e ensaio técnico Blender. A validação do jogo, DataStore real, publicação e IDs de produção permanecem pendentes. A auditoria da Etapa 15 começa após revisão desta entrega. [Roadmap](docs/roadmap.md)
