# Continuidade da produção

O [HANDOFF.md](../HANDOFF.md) descreve o estado do desenvolvimento remoto e os próximos passos. As verificações abaixo registram a base histórica da Fase 0.

## Retomar o trabalho na Fase 0

1. Ler [AGENTS.md](../AGENTS.md), [GDD](gdd.md), [arquitetura](arquitetura.md), [roadmap](roadmap.md) e o [plano da Aurora](aurora.md).
2. Conferir `origin`, estado do checkout e branch de trabalho antes de editar. Abrir alterações por PR para `main`.
3. Validar o build e executar o teste de inicialização do [README](../README.md) no Studio. Registrar versões, commit, comandos e resultados observados.
4. Reunir referências licenciadas da Aurora e revisar ficha anatômica e silhueta. Usar uma cena de teste do Studio exclusiva para validar importação e montaria.
5. Quando o prompt mestre integral estiver disponível, confrontá-lo com o GDD e as regras técnicas e registrar decisões divergentes no PR correspondente.

## Validação na Fase 0

O ambiente inicial é Codex Web com Cloud Linux x86_64. O repositório oficial estava vazio antes da inicialização e tinha `main` como branch padrão configurada.

| Verificação | Resultado observado |
| --- | --- |
| Rojo 7.7.1 · `rojo build default.project.json -o build/EquestrianWorld.rbxlx` e `rojo sourcemap default.project.json -o build/sourcemap.json` | Aprovada. O place XML e o mapa de origem contêm os três scripts nas classes e nos caminhos Roblox esperados. |
| Luau 0.749 · `luau-compile`, `luau-analyze src/shared/ProjectInfo.luau` e execução por `luau` | Compilação dos três arquivos aprovada. Análise estática e teste do nome e da imutabilidade de `ProjectInfo` aprovados. |
| Blender 4.3.2 · execução em modo headless e ida e volta FBX | Aprovada para uma armature sintética de um osso e uma malha de três vértices. A reimportação preservou o osso, a associação da malha à armature e os pesos. |
| Documentação e Git · verificação dos links relativos e `git diff --cached --check` | Aprovada. Os links internos resolvem e o diff preparado passa na verificação de espaços. |

### Validação pendente

- O Roblox Studio estava indisponível neste ambiente. Em uma estação com Studio, abrir o place gerado e rodar **Play**. Confirmar as mensagens de inicialização do servidor e do cliente e conferir o Explorer. Testar sincronização com o plugin Rojo se for usada na edição.
- Em um ambiente com Blender, revisar o ativo real da Aurora com referências e poses extremas, anotar eventos dos quatro cascos e aprovar o ciclo em velocidade normal e lenta. Levar o FBX da malha e do clipe ao Studio para verificar escala, hierarquia, skinning, marcha, colisão e replicação. O ativo e a referência de marcha ainda precisam ser produzidos ou selecionados.
- Validar montaria com dois clientes, respawn, uso simultâneo, latência e redesenho da câmera quando esses componentes existirem.
