# TTD — Tower Battles DB (TBDb)

Projeto Tabletop Simulator para o jogo de cartas/defesa de torres TBDb.

## Estado das versões

- `main`: base estável v0.5.7, preservada antes da revisão de interação.
- `software-atual`: desenvolvimento ativo, v0.5.8.
- `backup-1`, `backup-2` e `ancora`: pontos de preservação da base v0.5.7.
- `teste-1` a `teste-3`: ambientes de teste reutilizáveis.

## Instalação

1. Abra **Modding → Scripting → Global** no Tabletop Simulator.
2. Substitua o Global pelo arquivo `Global.lua` da branch/versão desejada.
3. Use **Save & Play**.
4. Envie a folha CustomDeck e o verso ao **Upload → Cloud Manager** e configure as URLs no painel inicial.

O pacote ZIP de cada entrega inclui os PNGs usados pelo CustomDeck. A HUD/peças do tabuleiro usam ASCII Art para a representação dinâmica; o PNG é usado nas faces físicas de cartas.

## Regras de desenvolvimento

Leia o arquivo `.agent` antes de criar branches ou alterar arquivos. Limite absoluto de 10 branches. A âncora e os backups são protegidos.

## Limitações conhecidas

A validação automatizada com mocks não substitui uma sessão no cliente TTS real. Catálogo e regras de terrenos ainda precisam de definição formal; ofertas são configuráveis pelo administrador e não são apresentadas como dados oficiais do PDF.
