# Guia de envio — Atlas800 e HUD física (v0.5.21)

O pacote precisa de **14 URLs**: 12 folhas do atlas, uma imagem de verso e uma placa HUD física.

| Campo no painel | Arquivo | Conteúdo |
|---|---|---|
| Atlas 01/12 a Atlas 11/12 | `TBDb_Atlas800_01_10x7.png` ... `TBDb_Atlas800_11_10x7.png` | 70 posições por folha, 10 colunas × 7 linhas |
| Atlas 12/12 | `TBDb_Atlas800_12_10x3.png` | 30 posições, 10 colunas × 3 linhas |
| URL do verso | `TBDb_CardBack.png` | Verso compartilhado das cartas |
| URL da placa HUD física | `TBDb_TableHUD_PlayerMat.png` | Sinalização transparente sob os blocos funcionais |

## Passo a passo

1. Abra o Cloud Manager do Tabletop Simulator.
2. Envie os 12 arquivos `TBDb_Atlas800_...png` individualmente e copie a URL gerada para cada campo correspondente. Não troque a ordem das folhas.
3. Envie `TBDb_CardBack.png` e copie sua URL para o campo do verso.
4. Envie `TBDb_TableHUD_PlayerMat.png` e copie sua URL para o campo da placa HUD física.
5. Cole as 14 URLs no painel e clique em **INICIAR / APLICAR VISUAIS**.
6. Espere a renderização terminar e confira um assento de cada orientação, a mão, as cinco ações, as pilhas, os mapas/terrenos, o campo e a trilha.

## Organização do atlas

- Folhas 01–11: 70 posições cada (10×7).
- Folha 12: 30 posições (10×3).
- Total: 800 posições.
- Origem: 790 arquivos verticais distintos do `Images.rar`, organizados na ordem original do arquivo.
- Posições 791–800: reservas com identificação explícita de arte ausente. Não são artes inventadas.
- Os 23 vínculos do catálogo atual que permanecem como candidatos têm uma faixa âmbar para revisão.

## Atenção ao conteúdo jogável

O atlas é uma biblioteca de imagens. O código ainda reconhece 100 nomes/entradas visuais atuais. Para transformar as demais imagens em cartas funcionais, ainda será preciso catalogar nome, tipo, custo, estatísticas, efeito, regras de compra/uso e ligação com a arte. Este passo não é feito apenas pelo envio das 12 folhas.

A placa física foi refeita para usar contornos e etiquetas sem painéis opacos grandes. O `Custom_Board` fica abaixo dos blocos interativos; a aparência final, a transparência e o alinhamento devem ser verificados no TTS real antes de considerar o HUD concluído.
