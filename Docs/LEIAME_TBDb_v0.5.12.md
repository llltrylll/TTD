# TBDb v0.5.12: tapetes visuais (ASCII / interface técnica)

O tapete é só uma **camada visual** sob os objetos nativos do TTS. Nada do motor, das regras, do catálogo, da economia, da trilha dos inimigos ou dos botões foi alterado.

## O que existe

| Arquivo | Função |
|---|---|
| `Assets/TBDb_Tapete_Jogador_v0.5.12.png` | tapete de cada assento (1946 x 1976 px, 256 px por unidade do TTS) |
| `Assets/TBDb_Tapete_Central_v0.5.12.png` | tapete da loja central, 3,90 x 3,90, sem texto (quatro assentos o leem de lados diferentes) |
| `tools/gerar_tapete.py` | gera os dois PNGs **a partir do layout real do `Global.lua`** (via `tools/export_layout.lua`) e a fixture de geometria |
| `tools/gerar_previa.py` | monta a prévia (`Docs/previa_*.png`) com as pegadas reais dos objetos |
| `tests/test_mat_v0512.lua` | confere posição e tamanho dos tapetes contra os objetos nativos, nos 4 assentos |

Se qualquer coordenada mudar em `player_layout`, rode `python3 tools/gerar_tapete.py` e o teste acusa o que ficou fora do lugar.

## Como o tapete é posicionado (o ponto crítico)

1. **Posição:** `local_to_world(pid, board_x, centro_z, 0.84)`, a mesma função que posiciona as cartas. Centro local (5,75; 5,66), tamanho 7,60 x 7,72.
2. **Rotação:** vem do vetor *frente* do assento (o mesmo eixo que `local_to_world` usa), arredondado a múltiplos de 90°. Imagem e objetos não divergem.
3. **Tamanho:** o TTS não documenta o tamanho base de um `Custom_Tile`. O script **mede** o tile criado (`getBoundsNormalized`) e corrige a escala até o tamanho no mundo ser exatamente o pedido. Roda de novo a cada atualização e é idempotente.
4. **Altura:** mesma do bloco liso antigo (centro 0,84; face em 0,8575), abaixo de todo objeto nativo.
5. O tile é **travado e não interativo**: não bloqueia cartas, arrastes nem colisões.

## Configuração (opcional)

Por padrão o jogo busca os PNGs em `https://raw.githubusercontent.com/llltrylll/ttd/teste-1/Assets/`. Isso só funciona **depois que os PNGs estiverem publicados nessa branch**. Para usar outro endereço ou ajustar, no console do TTS (`lua ...`):

```lua
TBDB_G.mat_assets.player = "https://.../TBDb_Tapete_Jogador_v0.5.12.png"
TBDB_G.mat_assets.center = "https://.../TBDb_Tapete_Central_v0.5.12.png"
TBDB_G.mat_assets.yaw = 180      -- se a imagem aparecer de cabeça para baixo (0, 90, 180 ou 270)
TBDB_G.mat_assets.enabled = false -- volta ao bloco liso da v0.5.11
```

Depois, clique em APLICAR VISUAIS (ou recarregue). Uma URL inválida cai no bloco liso automaticamente.

## O que o tapete desenha (e o que não desenha)

Os blocos nativos são opacos e cobrem o tapete. Por isso ele mostra só o que aparece: coluna-índice à esquerda (01 mão, 02 ações, 03 apoio, 04 mapas e terrenos, 05 campo, 06 trilha), moldura tracejada da mão, régua colorida e divisórias das 5 pilhas, colchetes de mapas, terrenos e inventários, réguas entre faixas e a entrada, a saída e a curva 10→11 da trilha.

**Não desenha** botões, caixas de ação nem os números das casas: esses já são botões nativos (31 no Campo, 21 na Trilha, 5 nas Ações). Textos dinâmicos continuam nos objetos nativos.
