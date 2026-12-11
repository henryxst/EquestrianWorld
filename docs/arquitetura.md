# Arquitetura Roblox

O Rojo mapeia três diretórios para os serviços declarados em [default.project.json](../default.project.json). Os sufixos `.server.luau` e `.client.luau` geram os pontos de entrada. Arquivos `.luau` sem esses sufixos viram ModuleScripts. Nesta fase ambos os pontos de entrada usam o módulo público `ProjectInfo` e emitem uma linha de diagnóstico no Studio.

| Camada | Responsabilidade |
| --- | --- |
| Servidor | Autorizar ações, manter a ocupação das montarias, controlar estado durável e validar acesso a recursos. |
| Cliente | Capturar intenções, operar câmera e UI, apresentar estados confirmados e sinalizar espera ou recusa. |
| Compartilhada | Tipos, constantes públicas e funções puras que ambos os lados precisarem usar. |
| Workspace | Mapa, colisão e entidades de jogo quando a primeira fatia for implementada. |

## Contratos propostos para a primeira fatia

- **Montaria**. O cliente solicita montar um identificador de cavalo. O servidor resolve a entidade, verifica se o jogador está vivo, permissão, distância e frequência, e reserva o cavalo antes de qualquer operação que ceda a execução. A confirmação replica o ocupante e o estado aos observadores.
- **Ciclo de vida**. Estados previstos: livre, montando, montado e desmontando. Rejeição ou falha libera reservas incompletas. Morte, respawn, saída e remoção do cavalo cancelam sessões, limpam conexões e restauram um estado consistente. Desmontagem exige um ponto seguro.
- **Movimento**. Validar colisão, inclinação, velocidade e estratégia de network ownership no Studio com dois clientes antes de escolher o controlador definitivo. O servidor decide transições e estabelece os limites de movimento. O ciclo visual segue o deslocamento medido para reduzir deslizamento.
- **Persistência futura**. Planejar chaves estáveis, versão de esquema e migrações para registros de cavalo, haras e genealogia. Para gravações concorrentes, avaliar `UpdateAsync`, idempotência, tratamento de erro e retry limitado. Executar em ambiente de teste com dados isolados.

## Critérios antes de expandir

Validar a montagem por dois clientes, a recusa de interação fora de alcance, a desmontagem segura, o respawn e a limpeza após desconexão. Conferir animação em observador remoto e simular latência. Adicionar outros serviços quando a fatia demandar contratos revisáveis e evidência no Studio.
