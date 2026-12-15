# TBDb — Tower Battles DB — Modo Normal v0.5.10

Esta revisão corrige a planta física do tabuleiro, o destino do descarte e a HUD auxiliar. Não é uma mudança de regras do jogo.

## Planta por jogador

Cada assento possui uma área individual orientada para o jogador. As quatro áreas ficam nos quadrantes da mesa e as lojas permanecem no centro.

- **Campo:** 30 espaços numerados, em 3 linhas × 10 colunas. Cada torre jogada ocupa uma posição específica. Recursos usados permanecem no Campo até a finalização.
- **Trilha:** 20 casas numeradas em serpentina, usadas por inimigos e torres de trilha.
- **Mão:** cartas físicas que podem ser arrastadas.
- **Apoio:** cinco zonas distintas — Deck Principal, Cemitério/Descarte, Deck de Inovação, Deck de Invocação e Extras.
- **Mapas:** dois espaços equipados e um inventário separado.
- **Terreno:** um espaço ativo por jogador e inventário separado.
- **Barra de ações:** Evoluir, +1 Moeda, Comprar 1, Caveira e 2 Dano (quando a regra permitir).

## Arraste e solte

1. Torre da mão → qualquer um dos 30 espaços livres do Campo.
2. Torre com HP que deve atuar na trilha → uma das 20 casas da Trilha.
3. Qualquer carta da mão → Cemitério/Descarte.
4. Recurso da mão → a ação correspondente na barra de ações.
5. Oferta de torre da loja central → Campo para comprar; ela entra no descarte. Loja → Cemitério para remover a oferta.
6. Oferta de mapa → Inventário de Mapas; depois Inventário → Espaço de Mapa 2.
7. Oferta de terreno → Inventário de Terrenos; depois Inventário → Terreno Ativo. Terreno ativo → inventário para retirar.

O objeto Cemitério é um alvo físico dedicado. A carta descartada mais recente aparece sobre a pilha; clique nela ou no Deck Principal para abrir o inspetor.

## HUD auxiliar

O painel **AUXÍLIO DA MESA | TBDb** fica separado do painel de inventário e permanece visível durante a partida. Ele mostra o jogador observado, mão/campo/deck/descarte, a carta selecionada e o destino correto de arraste. O texto está em uma área rolável para não cortar as instruções.

A HUD principal mantém cinco controles de fase: Resolver Dano, Gerar Moedas, Fechar Caixa, Mover Inimigos e Finalizar Turno. VISUAIS e ADMIN continuam como ferramentas temporárias de configuração/teste.

## Lojas compartilhadas

No centro: cinco ofertas de torres, três espaços/ofertas de mapas e três ofertas de terrenos. Todos os quatro jogadores acessam as mesmas ofertas. As compras respeitam os limites do motor de regras. Catálogo e preços de terrenos continuam configuráveis pelo administrador, pois não são definidos no PDF.

## Zonas de suporte do PDF

Deck de Inovação, Deck de Invocação e Extras agora têm espaços físicos separados e rotulados. Nesta versão são zonas de organização/referência; automação de clonagem e invocação desses decks não está implementada.

## Instalação

1. No Tabletop Simulator, abra **Modding → Scripting → Global**.
2. Substitua o Global pelo arquivo `Global.lua` deste pacote.
3. Clique em **Save & Play**.
4. Os PNGs CustomDeck são byte-idênticos aos da v0.5.8/v0.5.9. Uma mesa já salva deve conservar as URLs; numa mesa nova, envie a folha de faces e o verso ao Cloud Manager e configure as URLs no painel VISUAIS.

## Planta de referência

`Docs/PLANTA_DA_MESA_v0.5.10.png` mostra a distribuição em quadrantes, Campo, Trilha, cinco zonas de apoio e loja central. É uma planta esquemática, não uma captura do cliente TTS.

## Validação

Executar a partir da raiz do pacote:

- `texlua Tests/check_syntax.lua Global.lua`
- `texlua Tests/test_engine_v0510.lua Global.lua`
- `texlua Tests/test_tts_mock_v0510.lua Global.lua`
- `python Tests/validate_ui_xml_v0510.py Global.lua`

Os testes incluem quatro orientações, arraste para Campo e Cemitério, 30 espaços, 20 casas, cinco zonas de apoio, loja compartilhada, inventários e XML da HUD. Mock não substitui teste visual no cliente real do Tabletop Simulator; nenhuma sessão real do TTS foi executada nesta revisão.