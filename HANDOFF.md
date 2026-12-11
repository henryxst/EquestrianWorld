# Continuidade do desenvolvimento remoto

## Estado atual

A Etapa 13 segue em `dev/persistencia-seguranca`, com base no commit `79ca504` de `dev/interfaces-experiencia`. A revisão é incremental. [PR #11](https://github.com/henryxst/EquestrianWorld/pull/11)

O bootstrap central liga os serviços ao agregado versionado do mundo e conecta as interfaces prioritárias a projeções reais. A configuração padrão usa memória. O adaptador Roblox DataStore exige Studio e uma configuração isolada de teste. O mundo piloto aceita apenas um gravador com lease e fencing. O gateway bloqueia captura espacial, competição pelo cliente e transações bilaterais, embora os serviços puros permaneçam disponíveis para testes. [Modelo de ameaças, remotes e recuperação](docs/persistencia-seguranca.md)

## Registro de testes

| Verificação | Resultado |
| --- | --- |
| Luau CLI 0.749 · dez suítes anteriores | 253 regressões aprovadas, zero reprovadas. |
| `tests/WorldPersistence.test.luau` e `tests/PersistenceIntegration.test.luau` | 29 testes de persistência e segurança mais 2 testes de integração. Total de 284. |
| `luau --coverage` · doze suítes | WorldSchema 98/98, WorldSession 200/203, WorldSnapshots 41/43, MemoryStorage 26/26, RemoteGateway 61/63, TransportProtocol 27/27 linhas instrumentadas. |
| Simulações anteriores | Cinco scripts reexecutados com sucesso. |
| `luau-analyze` e Luau Language Server 1.70.1 | Análise dos módulos puros, testes e simulações aprovada. Todo `src` passou com definições oficiais da API Roblox e sourcemap. |
| `luau-compile`, Rojo 7.7.1 | 74 arquivos compilados. Build e sourcemap confirmaram 11 ModuleScripts novos nas camadas previstas. Os RemoteEvents são registrados pelo bootstrap em runtime. |
| Links internos e diff Git | Verificados. |

A simulação integral preservou cavalo capturado, estoque, XP, genoma da gestação, nascimento, resultado e premiação em três sessões. O segundo cenário recuperou uma falha interna durante compra de cavalo e uma confirmação de escrita perdida, sem duplicar débito ou cavalo. A implementação mantém a mesma revisão pendente quando a confirmação se perde, se recusa a sobrescrever uma sessão nova e bloqueia o mundo após falha inesperada de domínio. O cliente distingue uma ação registrada em sessão de um resultado já salvo. Em memória, a interface sinaliza que a sessão é temporária.

## Pendências e sequência

Nenhum jogo foi publicado e nenhum DataStore real foi acessado. Validação de orçamento, remotes, troca de servidor, dois clientes, UI mobile, latência e encerramento real depende do Roblox Studio e de um place de teste isolado. Comércio bilateral, captura espacial e inscrição/premiação por remotes ficam desabilitados no piloto. O próximo incremento, após revisão, é Contratos 3D. [Roadmap](docs/roadmap.md)
