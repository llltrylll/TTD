# TBDb v0.5.11 — Guia de mesa, interação e iconografia

## Iconografia

A v0.5.11 usa desenhos **ASCII Art** industriais, incorporados ao Global.lua. Não há imagens de ícones nem dependências externas.

Os símbolos são usados nos cinco depósitos, Campo, Trilha, Mapas, Terrenos, Loja, barra de ações, HUD auxiliar e nos cinco botões de fase. A folha de referência é `ASCII_ICONS_REFERENCE_v0.5.11.txt`.

## Organização da mesa

Cada assento tem um quadrante próprio, orientado para o jogador. O centro da mesa é reservado às lojas compartilhadas.

Cada quadrante possui faixas separadas:

1. **Mão:** cartas físicas na borda do jogador.
2. **Barra de ações:** Evoluir, +1 Moeda, Comprar 1, Caveira e 2 Dano quando permitido.
3. **Apoio:** Deck Principal, Cemitério/Descarte, Deck de Inovação, Deck de Invocação e Extras.
4. **Mapas e terrenos:** dois espaços de mapa, Inventário de Mapas, Terreno Ativo e Inventário de Terrenos.
5. **Campo:** 30 espaços numerados (3×10).
6. **Trilha:** 20 casas numeradas em serpentina.

Cada espaço de apoio mostra seu desenho ASCII e nome. Campo e Trilha exibem o pictograma no cabeçalho. Inventários e espaços vazios repetem os símbolos de mapa e terreno.

## Destinos de arraste

**Torre da mão:** arraste para qualquer uma das 30 posições livres do Campo. A carta ocupa a posição correspondente e não fica numa pilha genérica.

**Torre de trilha:** se tiver HP e a regra permitir colocação na trilha, arraste para uma das 20 casas. O motor valida as condições.

**Carta da mão para descarte:** arraste qualquer carta para o bloco físico **CEMITÉRIO / DESCARTE**. A carta entra na pilha de descarte e a última fica visível no topo. Clique nela para consultar toda a pilha.

**Carta de recurso:** arraste para a ação correspondente na barra de ações. Recursos usados ficam no Campo até a finalização.

**Loja de torres:** arraste uma oferta para uma posição do Campo para comprar; ela entra no descarte. Arraste a oferta para o Cemitério para removê-la do meio, pagando o custo do motor.

**Loja de mapas:** arraste uma oferta central para o Inventário de Mapas; depois, do inventário para o Espaço de Mapa 2. O Mapa 1 é o inicial.

**Terrenos:** oferta central → Inventário de Terrenos → Terreno Ativo. Arraste o terreno ativo de volta ao inventário para retirar ou trocar.

## Cinco áreas de apoio

- **Deck Principal:** pilha de compra; topo clicável abre a rotação.
- **Cemitério / Descarte:** destino das cartas usadas/descartadas; topo clicável abre o inventário.
- **Deck de Inovação:** almanaque de cartas obtidas por efeitos.
- **Deck de Invocação:** cartas-fonte de invocação.
- **Extras:** cartas separadas para clonagem recorrente.

As três últimas zonas são áreas de organização/referência; clonagem e invocação automáticas ainda não estão implementadas.

## HUD auxiliar

O painel **AUXÍLIO DA MESA | TBDb FIELD HQ** é separado do inspetor de deck e permanece visível durante a partida. Repete a iconografia física, mostra contagens de mão/campo/deck/cemitério/mapas/terrenos, carta selecionada e destino correto de arraste. O bloco de instruções é rolável.

O inspetor abre ao clicar no Deck Principal ou na carta do topo do Cemitério. Exibe a ordem completa de compra, mão, Campo, descarte, fila de inimigos, Trilha, mapas e terrenos.

## Instalação

1. Faça backup do save/mesa e do Global atual.
2. No Tabletop Simulator, abra **Modding → Scripting → Global**.
3. Substitua o conteúdo pelo arquivo `Global.lua` deste pacote.
4. Clique em **Save & Play**.
5. Os PNGs CustomDeck são idênticos aos da versão anterior. As URLs salvas devem continuar válidas; não é necessário reenviar as texturas por causa dos ícones ASCII.

## Validação e limite

Sintaxe Lua, motor, XML, validação de iconografia e mock de quatro assentos foram aprovados. O mock verifica que todos os pictogramas são renderizados como botões de texto nos marcadores físicos. Não foi executada sessão dentro do cliente real do Tabletop Simulator; escala e legibilidade vistas de cima ainda precisam de inspeção no cliente.