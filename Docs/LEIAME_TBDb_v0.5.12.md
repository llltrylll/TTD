# TBDb v0.5.12: tapetes visuais, loja de 6 torres, trilha do PDF e layout em cruz (ASCII / interface técnica)

O tapete é só uma **camada visual** sob os objetos nativos do TTS. Nesta versão também mudam, a pedido, três coisas de jogo/layout: loja com **6 torres** + zona de **queima**, trilha de **36 casas** do PDF e **layout em cruz**.

## Layout em cruz

Cada jogador fica no **seu lado da mesa** (N, S, L, O), com o tabuleiro **centrado no eixo do assento** e virado para o centro. Nada de pinwheel conectado. O centro é da loja.

- O ponto de partida é sempre a zona de mão real do jogador (`getHandTransform`). O tabuleiro avança até **8,95** unidades à frente da mão (`mat_z_max`).
- A **trilha é uma peça própria ao lado direito** do tabuleiro (7,50 x 5,10, folga 0,50), para não pedir profundidade extra.
- **Distância necessária do assento ao centro:** `8,95 + meia-loja (2,8 ou 3,9) + 0,3`, ou seja, cerca de 12,1 a 13,2. Rode `lua TBDB_SeatReport()` no console do TTS: cada assento imprime `espaco: ... OK` ou `APERTADO`.

## Loja central (coordenadas do mundo, centro da mesa em 0,0)

| Faixa | Conteúdo |
|---|---|
| z -2,42 | barra nativa `LOJA CENTRAL DE TORRES  |  6 OFERTAS` |
| z -1,62 | **6 torres** (0,92 x 1,26, passo 1,12) |
| z -0,62 | barras `MAPAS` e `TERRENOS` |
| z +0,45 | **3 mapas** (esquerda) e **3 terrenos** (direita), nas mesmas colunas das torres |
| z +2,03 | **DESCARTE DA LOJA** (6,70 x 0,95) |

Tapete da loja: 7,80 x 5,60. As posições estão em `TBDB.SHOP_LAYOUT` (um só lugar).

**Queimar:** arraste uma **torre ou mapa** da loja para o DESCARTE DA LOJA. O jogador paga o custo da carta, ela sai e **entra outra no lugar** (regra do PDF, p.7). Pode queimar quantas quiser no turno, não gasta a compra do turno e exige moedas (sem moedas, nada acontece). Comprar continua sendo arrastar a torre para o Campo (ou o mapa/terreno para o inventário). O terreno não tem regra de remoção no PDF e **não** pode ser queimado. A loja de terrenos continua vazia até o administrador cadastrar ofertas (`TBDB.add_terrain_offer`).

## Trilha do PDF (36 casas), numeração 36 -> 01

`TBDB.TRAIL_PDF` guarda o caminho da p.4 (grade 7 x 11; `tools/trilha_pdf.json`). **Os inimigos entram na casa 36 (alto à esquerda, verde) e a trilha termina na casa 01 (embaixo à esquerda, vermelha, marcada X): inimigo na 01 desclassifica o jogador.** As setas (`> < ^ v`; `^` = para longe do jogador) apontam sempre para a casa seguinte.
Internamente a entrada continua sendo `pos = 1` e o fim `pos = trail_len`; só o número exibido é invertido (`TBDB.casa_num(pos) = 37 - pos`), inclusive nas mensagens do log, no status dos inimigos e nas torres de trilha. `trail_len` padrão é **36** (antes 20): os inimigos andam mais antes de eliminar alguém, revise o equilíbrio. Jogos salvos mantêm o `trail_len` antigo.

**Posições são código, não imagem.** Cada casa da Trilha (36) e do Campo (30) agora é **um objeto nativo** colocado por `local_to_world`, a mesma função que posiciona as cartas que caem nela, com o número num único botão no centro do próprio objeto. Antes os números eram botões espalhados num bloco grande, por coordenadas locais do bloco, caminho que o teste não conseguia confirmar. O teste confere casa por casa (36 x 4 e 30 x 4) que o objeto está onde inimigos, torres e cartas são colocados.
Se mesmo assim a trilha aparecer de ponta-cabeça no TTS, rode `lua TBDB_TrilhaInverter()` (gira 180° e recoloca tudo; rode de novo para voltar).

## Mão

A mão **não tem limite**: 5 é só a compra inicial e a de fim de turno. Até 7 cartas ficam lado a lado (passo 0,95); acima disso o leque se comprime (passo = 5,8/(n-1)) para ficar sempre dentro da moldura da mão, e cada carta fica um pouco acima da anterior para a sobreposição ser estável. O log não mostra mais "mão N/5".

## Peças do tapete

| Arquivo | Função |
|---|---|
| `Assets/TBDb_Tapete_Mao_v0.5.12.png` | MÃO + AÇÕES |
| `Assets/TBDb_Tapete_Base_v0.5.12.png` | BASE: apoio, mapas e terrenos, campo 3x10 |
| `Assets/TBDb_Tapete_Trilha_v0.5.12.png` | moldura da TRILHA (peça ao lado) |
| `Assets/TBDb_Tapete_Loja_v0.5.12.png` | LOJA central, sem texto |
| `tools/gerar_tapete.py` | gera os PNGs **a partir do layout real do `Global.lua`** (via `tools/export_layout.lua`) e a fixture |
| `tools/gerar_previa.py` | prévias `Docs/previa_*.png` com as pegadas reais |
| `tests/test_mat_v0512.lua` | peças alinhadas aos objetos nativos nos 4 assentos |
| `tests/test_loja_trilha_v0512.lua` | loja de 6, queima, trilha de 36 casas, mão com mais de 5 cartas, layout em cruz |

Se qualquer coordenada mudar em `player_layout`/`SHOP`, rode `python3 tools/gerar_tapete.py` e os testes acusam o que ficou fora do lugar.

## Como o tapete é posicionado

1. **Posição:** `local_to_world`, a mesma função das cartas, uma vez por peça (cada peça tem o seu x e z no `mat_tile_spans`).
2. **Rotação:** vem do vetor *frente* do assento, arredondado a múltiplos de 90°.
3. **Tamanho:** o TTS não documenta o tamanho base de um `Custom_Tile`; o script **mede** (`getBoundsNormalized`) e corrige a escala até bater, a cada atualização.
4. **Altura:** centro 0,84, abaixo de todo objeto nativo. Tile travado e não interativo.

## Configuração (opcional)

PNGs buscados em `https://raw.githubusercontent.com/llltrylll/TTD/teste-1/Assets/`. No console do TTS:

```lua
TBDB_G.mat_assets.yaw = 180       -- se a imagem aparecer de cabeça para baixo (0, 90, 180, 270)
TBDB_G.mat_assets.enabled = false -- volta ao bloco liso da v0.5.11
```

`lua TBDB_MatDiagnostic()` imprime posição esperada x real, desvio, tamanho e yaw de cada peça. `lua TBDB_SeatReport()` mede a mesa.

## Limites

Nada foi testado no TTS real (só mock). O tamanho do botão de rótulo de cada casa segue a mesma fórmula dos demais rótulos nativos; se o texto parecer grande ou pequeno demais no TTS real, ajustar `add_cell_label`.


## Assets automáticos
Ao carregar, o jogo lista a pasta `Assets/` do GitHub (`llltrylll/TTD`, branch `teste-1`) e aplica sozinho, pelo nome, a folha de faces (`*CardFaces*`), o verso (`*CardBack*`) e os quatro tapetes (`*Tapete_Mao|Base|Trilha|Loja*`). Arquivo novo com o mesmo nome muda de URL sozinho (`?v=sha`). URL digitada à mão na UI tem prioridade. `lua TBDB_AutoAssets()` refaz a busca. Se a folha de cartas/verso não estiverem na pasta, o chat avisa quais faltam.
Pacote de teste: `python3 tools/empacotar_teste.py` gera `TBDb_v0.5.12_TESTE.zip` (save pronto + Global.lua + LEIA-ME).

## Escala do layout (padrão 2.0)
A geometria é desenhada em unidades de projeto (escala 1, peças miúdas: casas de 0,54). O jogo multiplica posições e tamanhos por `TBDB_G.layout_scale` (padrão 2.0): casas do Campo/Trilha ~1,1, loja 15,6×11,2. Alturas (y) não mudam. Assentos precisam ficar a ~26,3 do centro (escala 2). Comandos: `lua TBDB_Escala(3)` (0.5 a 4), `lua TBDB_SeatReport()`. Um chão escuro 90×90 (`SHARED|GROUND`) cobre a mesa; `lua TBDB_G.ground=false` o remove.

## Refeito: tapetes visíveis e posições dos blocos (v0.5.12, ajuste final)

- **Causa:** os blocos nativos decorativos (tabuleiro verde do campo, trilha marrom, casas, barra de ações, pilhas) eram opacos e ficavam *acima* da peça PNG, escondendo o tapete.
- **Agora:** esses blocos ficam em y=0.78, **abaixo** da peça (topo da peça = 0.8575). Quem aparece é a arte PNG, que desenha cada casa na posição real (mão, 5 ações, 5 pilhas, mapas/terrenos + inventários, campo 3x10, 36 casas da trilha, loja e zona de queima). Só os rótulos (botões) flutuam por cima da arte (y≈0.89). Cartas e objetos de jogo continuam acima do tapete.
- **Espaçamento:** mão 2.55, ações 3.75, pilhas 4.72, mapas/terrenos 5.83, campo 6.87/7.52/8.17 (unidades de projeto, ×escala 2). Assentos a 29 unidades do centro.
- `tools/gerar_tapete.py` redesenha os PNGs e o fixture a partir do layout real; rode de novo se mudar qualquer coordenada.
- `tools/gerar_previa.py` está obsoleto (assumia blocos opacos); a prévia agora é o próprio PNG em `Assets/`.
- Não verificado no TTS real: apenas no mock (teste confere alturas: bloco plano ≤ 0.8225, rótulo ≥ 0.8575).

## Assentos fixos em cruz (corrige tapetes empilhados)

Antes a posição de cada tapete vinha só da zona de mão do TTS; num save com zonas de mão perto do centro (ou viradas errado) os quatro tapetes ficavam um dentro do outro. Agora o modo padrão `auto` usa a zona de mão **só se** ela estiver no lado certo, virada para o centro e longe o bastante; caso contrário usa uma âncora fixa (White sul, Brown norte, Red oeste, Blue leste, ~28 unidades do centro na escala 2). `lua TBDB_Assentos("fixo"|"mao"|"auto")` troca o modo; `TBDB_SeatReport()` informa a origem de cada assento. Teste: `tests/test_assentos_v0512.lua` (com zonas de mão ruins, nenhum tapete se sobrepõe; no modo `mao` o teste reproduz a sobreposição).

## Atlas800 (cartas com arte)

- Fonte: 12 folhas PNG (`TBDb_Atlas800_01_10x7.png` … `_11_10x7.png`, `_12_10x3.png`) e `TBDb_CardBack.png`, enviadas pelo GUIA_UPLOAD_ATLAS800 (ver `Docs/atlas800/`).
- Mapeamento: `Docs/atlas800/MAPEAMENTO_CATALOGO_100_PARA_ATLAS_800.csv` (100 nomes) e `INDICE_ATLAS_800_CARTAS.csv` (800 posições). A tabela `CARD_ATLAS` no `Global.lua` é gerada por `tools/gerar_atlas800.py`.
- Cada carta usa a sua folha e a sua casa; o CardID do TTS é `folha*100 + (casa-1)`.
- 90 nomes têm arte (67 confirmados, 23 candidatos a revisar). 10 não têm arte no atlas e aparecem como bloco com o nome.
- Carregamento: automático pelo GitHub (Assets/) ou manual com `TBDB_Atlas("url1 … url12 urlVerso")`.
- Pendente: `TBDb_TableHUD_PlayerMat.png` (placa do HUD citada no guia) não veio no ZIP.
- O campo "URL da folha de faces" da tela inicial ficou obsoleto (a folha única 10×10 não é mais usada).

## Correções do Atlas800 (sniper) e menu do clique direito

- **Sniper Lv1** estava apontando para o vilão (`Villan sniper lv1`, folha 10 casa 43). Corrigido para o Sniper de jogador (folha 7, casa 5), conferido visualmente. A correção fica em `CORRECOES` no `tools/gerar_atlas800.py`, para não se perder ao regenerar a tabela.
- **Sniper Lv4**: a única entrada encontrada era o vilão (`Villan sniper lv4`, folha 5 casa 21). Sem versão de jogador, a carta aparece como bloco com o nome.
- **Clique direito numa carta da mão**: menu nativo do TTS (`addContextMenuItem`), que chama as mesmas ações dos botões. Teste: `tests/test_atlas800_v0512.lua` (o menu aparece e "Gerar +1 moeda" soma 1 moeda e tira a carta da mão).
- **Não verificado no TTS real:** arrastar cartas. Os botões de clique sobre as cartas continuam; se o arrasto não responder, o próximo passo é tirar esses botões e usar só o menu.
