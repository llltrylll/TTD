# TBDb v0.5.12: tapetes visuais (ASCII / interface técnica)

O tapete é só uma **camada visual** sob os objetos nativos do TTS. Nada do motor, das regras, do catálogo, da economia, da trilha dos inimigos ou dos botões foi alterado.

## O que existe

Como no jogo físico (regras.pdf: Trilha, Base e Meio/loja são peças separadas), cada assento tem **três peças** com folga de 0,09 entre elas, e a loja é uma peça central.

| Arquivo | Função |
|---|---|
| `Assets/TBDb_Tapete_Mao_v0.5.12.png` | MÃO + AÇÕES (1946 x 532 px) |
| `Assets/TBDb_Tapete_Base_v0.5.12.png` | BASE: apoio (5 pilhas), mapas e terrenos, campo 3x10 (1946 x 1073 px) |
| `Assets/TBDb_Tapete_Trilha_v0.5.12.png` | TRILHA de inimigos (1946 x 325 px) |
| `Assets/TBDb_Tapete_Loja_v0.5.12.png` | LOJA central, 3,90 x 3,90, sem texto (quatro assentos a leem de lados diferentes) |
| `tools/gerar_tapete.py` | gera os PNGs **a partir do layout real do `Global.lua`** (via `tools/export_layout.lua`) e a fixture de geometria |
| `tools/gerar_previa.py` | monta a prévia (`Docs/previa_*.png`) com as pegadas reais dos objetos |
| `tools/trilha_pdf.json` | caminho de 36 casas extraído do PDF (ver "Pendência: trilha") |
| `tests/test_mat_v0512.lua` | confere posição, tamanho e orientação das peças contra os objetos nativos, nos 4 assentos |

Se qualquer coordenada mudar em `player_layout`, rode `python3 tools/gerar_tapete.py` e o teste acusa o que ficou fora do lugar. Os cortes entre peças (`TBDB.mat_tile_spans`) saem do próprio layout.

## Como o tapete é posicionado (o ponto crítico)

1. **Posição:** `local_to_world(pid, board_x, centro_z, 0.84)`, a mesma função que posiciona as cartas, uma vez por peça. Largura 7,60 em todas; os cortes ficam no meio das folgas reais entre as faixas.
2. **Rotação:** vem do vetor *frente* do assento (o mesmo eixo que `local_to_world` usa), arredondado a múltiplos de 90°. Imagem e objetos não divergem.
3. **Tamanho:** o TTS não documenta o tamanho base de um `Custom_Tile`. O script **mede** o tile criado (`getBoundsNormalized`) e corrige a escala até o tamanho no mundo ser exatamente o pedido. Roda de novo a cada atualização e é idempotente.
4. **Altura:** mesma do bloco liso antigo (centro 0,84; face em 0,8575), abaixo de todo objeto nativo.
5. O tile é **travado e não interativo**: não bloqueia cartas, arrastes nem colisões.

## Configuração (opcional)

Por padrão o jogo busca os PNGs em `https://raw.githubusercontent.com/llltrylll/ttd/teste-1/Assets/`. Isso só funciona **depois que os PNGs estiverem publicados nessa branch**. Para usar outro endereço ou ajustar, no console do TTS (`lua ...`):

```lua
TBDB_G.mat_assets.hand  = "https://.../TBDb_Tapete_Mao_v0.5.12.png"
TBDB_G.mat_assets.base  = "https://.../TBDb_Tapete_Base_v0.5.12.png"
TBDB_G.mat_assets.track = "https://.../TBDb_Tapete_Trilha_v0.5.12.png"
TBDB_G.mat_assets.shop  = "https://.../TBDb_Tapete_Loja_v0.5.12.png"
TBDB_G.mat_assets.yaw = 180      -- se a imagem aparecer de cabeça para baixo (0, 90, 180 ou 270)
TBDB_G.mat_assets.enabled = false -- volta ao bloco liso da v0.5.11
```

Depois, clique em APLICAR VISUAIS (ou recarregue). Uma URL inválida em `base` cai no bloco liso; em outra peça, só aquela peça some.

**Diagnóstico:** `lua TBDB_MatDiagnostic()` no console do TTS imprime, para cada peça, posição esperada, posição real, desvio, tamanho e yaw.

## O que o tapete desenha (e o que não desenha)

Os blocos nativos são opacos e cobrem o tapete. Por isso ele mostra só o que aparece: coluna-índice à esquerda (01 mão, 02 ações, 03 apoio, 04 mapas e terrenos, 05 campo, 06 trilha), moldura tracejada da mão, régua colorida e divisórias das 5 pilhas, colchetes de mapas, terrenos e inventários, e na peça da trilha a entrada, a saída e a curva 10→11 da trilha atual de 20 casas.

**Não desenha** botões, caixas de ação nem os números das casas: esses já são botões nativos (31 no Campo, 21 na Trilha, 5 nas Ações). Textos dinâmicos continuam nos objetos nativos.

## Pendência: trilha

O PDF (página 4) mostra uma trilha de **36 casas** em ziguezague numa grade 7 x 11 (extraída em `tools/trilha_pdf.json`, com entrada embaixo à esquerda e saída à esquerda). A trilha do jogo continua com **20 casas em 2 fileiras**. Refazer exige espaço que o assento não tem hoje (ver relatório) e alterar `trail_len` (motor), `add_player_track` e os testes da trilha.
