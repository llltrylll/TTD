# TBDb v0.5.10 — Guia de mesa e interação

## Organização da mesa

Cada assento tem um quadrante próprio, orientado para o jogador. O centro da mesa é reservado às lojas compartilhadas.

Cada quadrante possui, em faixas separadas:

1. **Mão:** cartas físicas na borda do jogador.
2. **Barra de ações:** Evoluir, +1 Moeda, Comprar 1, Caveira e 2 Dano quando permitido.
3. **Apoio:** Deck Principal, Cemitério/Descarte, Deck de Inovação, Deck de Invocação e Extras.
4. **Mapas e terrenos:** dois espaços de mapa, Inventário de Mapas, Terreno Ativo e Inventário de Terrenos.
5. **Campo:** 30 espaços numerados (3×10).
6. **Trilha:** 20 casas numeradas em serpentina.

## Destinos de arraste

**Torre da mão:** arraste para qualquer uma das 30 posições livres do Campo. A carta ocupa a posição correspondente e não fica mais numa pilha genérica.

**Torre de trilha:** se tiver HP e a regra permitir colocação na trilha, arraste para uma das 20 casas. O motor continua validando as condições.

**Carta da mão para descarte:** arraste qualquer carta para o bloco físico **CEMITÉRIO / DESCARTE**. A carta sai da mão e entra na pilha do descarte. A carta mais recente fica visível sobre o marcador. Clique nela para consultar toda a pilha.

**Carta de recurso:** arraste para a ação correspondente na barra de ações. Recursos usados ficam no Campo até a finalização do turno.

**Loja de torres:** arraste uma oferta para uma posição do Campo para comprar; ela entra no descarte. Arraste a oferta para o Cemitério para removê-la do meio, pagando o custo do motor.

**Loja de mapas:** arraste uma das ofertas centrais para o Inventário de Mapas. Depois arraste do inventário para o Espaço de Mapa 2. O Mapa 1 é o mapa inicial.

**Terrenos:** oferta central → Inventário de Terrenos → Terreno Ativo. Arraste o terreno ativo de volta ao inventário para retirar ou trocar.

## Cinco áreas de apoio

- **Deck Principal:** pilha de compra, com topo clicável para inspecionar a ordem.
- **Cemitério / Descarte:** destino físico das cartas usadas/descartadas; topo clicável abre o inventário completo.
- **Deck de Inovação:** almanaque de cartas que podem entrar por efeitos.
- **Deck de Invocação:** cartas-fonte para invocações.
- **Extras:** cartas do deck de invocação separadas para clonar com frequência.

As três últimas zonas são áreas de organização/referência. A automação de clonagem e invocação ainda não está implementada nesta versão.

## HUD auxiliar

O painel **AUXÍLIO DA MESA | TBDb** é separado do inspetor de deck e permanece visível durante a partida. Ele mostra jogador observado, cartas na mão, ocupação do Campo, deck, cemitério, mapas, terrenos, carta selecionada e destino correto de arraste. O bloco de instruções é rolável.

O inspetor abre ao clicar no Deck Principal ou na carta do topo do Cemitério. Ele exibe a ordem completa de compra, mão, Campo, descarte, fila de inimigos, trilha, mapas e terrenos.

## Regras documentadas e provisórias

- Campo 3×10, dois espaços de mapa e zonas de Deck de Inovação / Extras / Campo seguem o desenho do PDF original.
- O final do turno descarta cartas usadas, cartas da mão e dinheiro não gasto; depois compra cinco cartas.
- O catálogo e preços de terrenos continuam configuráveis pelo administrador, pois o PDF não define valores/regras desses terrenos.
- A loja central mantém cinco ofertas de torres, três espaços/ofertas de mapas e três ofertas de terrenos.

## Limite de validação

Sintaxe Lua, motor, XML e mock de quatro assentos foram aprovados. Não foi executada sessão dentro do cliente real do Tabletop Simulator; física, escala e legibilidade final ainda precisam de inspeção no cliente.