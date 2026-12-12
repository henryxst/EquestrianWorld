# Leilões · Contrato piloto

O módulo `AuctionRound` guarda a revisão da rodada e a proposta em primeiro lugar. Rejeita valor inválido, autorrepique, proposta do dono, revisão antiga, queda abaixo do incremento mínimo e tentativa após a hora de encerramento. O relógio observado não retrocede. Durante a checagem de elegibilidade, outra proposta ou encerramento não pode avançar. O encerramento repetido devolve a mesma proposta líder.

A checagem de saldo do simulador representa apenas elegibilidade. A proposta vencedora é uma intenção, e a rodada não movimenta SEL, animal ou recibo. Um usuário pode perder elegibilidade depois de propor. Por essa razão a exposição informa que leilões estão em preparação e o gateway permanece fechado.

A próxima integração de leilões exige reserva de animal sob a autoridade do registro, custódia de SEL com liberação do lance superado, recibo único de liquidação, devolução idempotente, política de prazo e reconciliador para perda de processo. Em teste, force falhas antes e depois de cada publicação e confirme os dois saldos e a propriedade do cavalo depois do restauro. [Sinalizadores](feature-flags.md)
