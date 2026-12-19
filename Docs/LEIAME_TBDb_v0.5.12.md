# TBDb v0.5.12: tapetes visuais, loja de 6 torres, trilha do PDF e layout em cruz (ASCII / interface técnica)

O tapete é só uma **camada visual** sob os objetos nativos do TTS. Nesta versão também mudam, a pedido, três coisas de jogo/layout: loja com **6 torres** + zona de **queima**, trilha de **36 casas** do PDF e **layout em cruz**.

## Layout em cruz

Cada jogador fica no **seu lado da mesa** (N, S, L, O), com o tabuleiro **centrado no eixo do assento** e virado para o centro. Nada de pinwheel conectado. O centro é da loja.

- O ponto de partida é sempre a zona de mão real do jogador (`getHandTransform`). O tabuleiro avança até **8,4** unidades à frente da mão (`mat_z_max`).
- A **trilha é uma peça própria ao lado direito** do tabuleiro (7,50 x 5,10, folga 0,50), para não pedir profundidade extra.
- **Distância necessária do assento ao centro:** `8,4 + meia-loja (2,8 ou 3,9) + 0,3`, ou seja, cerca de 11,5 a 12,6. Rode `lua TBDB_SeatReport()` no console do TTS: cada assento imprime `espaco: ... OK` ou `APERTADO`.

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

## Trilha do PDF (36 casas)

`TBDB.TRAIL_PDF` guarda o caminho da p.4 (grade 7 x 11; conferido com `tools/trilha_pdf.json`). Casa 1 = entrada (verde, embaixo à esquerda); casa 36 = fim (vermelha: inimigo ali desclassifica o jogador). Cada casa é um botão nativo numerado com a **seta** da direção seguinte (`> < ^ v`; `^` = para longe do jogador). `trail_len` padrão agora é **36** (antes 20), então os inimigos andam mais antes de eliminar alguém: revise o equilíbrio. Jogos salvos mantêm o `trail_len` que já tinham.
Inimigos e torres de trilha agora ficam na casa real (`pos`), não na ordem da fila.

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
| `tests/test_loja_trilha_v0512.lua` | loja de 6, queima, trilha de 36 casas, layout em cruz |

Se qualquer coordenada mudar em `player_layout`/`SHOP`, rode `python3 tools/gerar_tapete.py` e os testes acusam o que ficou fora do lugar.

## Como o tapete é posicionado

1. **Posição:** `local_to_world`, a mesma função das cartas, uma vez por peça (cada peça tem o seu x e z no `mat_tile_spans`).
2. **Rotação:** vem do vetor *frente* do assento, arredondado a múltiplos de 90°.
3. **Tamanho:** o TTS não documenta o tamanho base de um `Custom_Tile`; o script **mede** (`getBoundsNormalized`) e corrige a escala até bater, a cada atualização.
4. **Altura:** centro 0,84, abaixo de todo objeto nativo. Tile travado e não interativo.

## Configuração (opcional)

PNGs buscados em `https://raw.githubusercontent.com/llltrylll/ttd/teste-1/Assets/`. No console do TTS:

```lua
TBDB_G.mat_assets.yaw = 180       -- se a imagem aparecer de cabeça para baixo (0, 90, 180, 270)
TBDB_G.mat_assets.enabled = false -- volta ao bloco liso da v0.5.11
```

`lua TBDB_MatDiagnostic()` imprime posição esperada x real, desvio, tamanho e yaw de cada peça. `lua TBDB_SeatReport()` mede a mesa.

## Limites

Nada foi testado no TTS real (só mock). A posição dos botões da trilha segue a convenção dos botões antigos do Campo/Trilha; se saírem deslocados no TTS real, é a escala do bloco (ver relatório).
