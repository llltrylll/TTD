# TBDb — Modo Normal v0.5.9

## Objetivo desta revisão

A mesa foi reorganizada em quatro quadrantes, um para cada jogador, com as lojas no centro compartilhado. O jogador interage principalmente arrastando cartas para a zona desejada. O HUD principal mantém apenas as cinco fases do turno.

## O que mudou

- Quatro áreas individuais usam o `handTransform` do assento, então cada quadrante gira para o jogador correspondente. O layout não usa o primeiro jogador como origem para os outros três.
- Loja central de torres: cinco ofertas compartilhadas.
- Loja central de mapas: três posições compartilhadas.
- Loja central de terrenos: exatamente três posições públicas; todos os quatro jogadores podem comprar.
- Cada jogador possui um único terreno ativo e um inventário privado. Ao equipar outro, o terreno anterior volta ao inventário.
- Compra de terreno: arraste da loja central para o inventário pessoal. Equipamento: arraste do inventário para TERRENO ATIVO. Retirada: arraste do terreno ativo de volta ao inventário.
- Trilha: um tabuleiro por jogador, com 20 casas numeradas em matriz 5×4. Não são mais criados 20 blocos vazios separados. Inimigos reais são cartas `CustomDeck` sobre as casas e exibem HP/armadura/fila em uma faixa dinâmica.
- Cartas de mão, mercado, inimigos e mapas mantêm as faces da folha CustomDeck. Os demais marcadores usam ASCII Art.
- DECK e DESCARTE são clicáveis. Abrem o inventário completo e rolável do dono.
- O inventário apresenta a ordem de compra (próxima carta primeiro), mão, campo/recursos, descarte, próxima wave, inimigos na trilha, torres na trilha, espaços/inventário de mapas e terreno equipado/inventário de terrenos.
- A altura do inventário acompanha a quantidade de linhas, sem cortar o conteúdo no fim de partidas longas.
- HUD principal: resolver dano, gerar moedas, fechar caixa, mover inimigos e finalizar turno. VISUAIS e ADMIN continuam como ferramentas temporárias de configuração/teste.
- A barra de soltar cartas usa símbolos ASCII para DESC, EVO, MOEDA, COMPRA, CAVEIRA e DANO.

## Layout

Consulte `Docs/MAPA_DA_MESA_ASCII_v0.5.9.txt` para a planta da mesa. `Assets/PREVIEW_INIMIGOS.png` mostra as 25 faces ASCII de inimigos usadas pela folha de cartas.

## Texturas e instalação

A folha de faces e o verso são os mesmos assets da v0.5.8. **Não é necessário enviar as imagens novamente** se as URLs já estão salvas na mesa. O estado serializado preserva `card_assets.face` e `card_assets.back`.

1. Abra a mesa no Tabletop Simulator e acesse **Modding → Scripting → Global**.
2. Faça uma cópia do Global atual fora do editor.
3. Substitua o conteúdo completo pelo arquivo `Global.lua` deste pacote. Não cole por cima de partes do script antigo.
4. Clique em **Save & Play**.
5. Se as faces continuarem sem carregar, abra **VISUAIS** e confira/reaplique as URLs já existentes do Cloud Manager. Só reenvie a folha/verso caso as URLs tenham sido apagadas ou os assets tenham sido removidos.

## Como jogar — fluxo físico

**Sua mão:** arraste cartas para CAMPO, para uma casa numerada da TRILHA, ou para um símbolo da barra de ações.

**Loja de torres:** arraste uma oferta para CAMPO para comprar. Arraste para a zona DESCARTE para remover pagando seu preço.

**Terrenos:** arraste uma oferta central para o inventário pessoal; depois arraste uma carta de terreno para o único espaço TERRENO ATIVO. Arraste o terreno ativo de volta ao inventário para trocar.

**Mapas:** arraste a oferta para o inventário privado; depois equipe-a no espaço 2. O espaço 1 contém o mapa inicial.

**Inventário completo:** clique no marcador DECK ou DESCARTE de qualquer jogador para inspecionar a rotação e todos os estados desse jogador. O painel é rolável.

## Regras e dados provisórios

O PDF confirma fases, lojas de cartas e espaços de mapa, mas não contém um catálogo completo nem preços/efeitos de terrenos. Por isso, as três ofertas de terrenos são cadastradas pelo administrador. Preço, renda e efeito são parâmetros de cada oferta, não dados oficiais inferidos. A renda configurada entra na fase financeira. O catálogo de mapas `Verdun`/`Shrangi La` também permanece legado/provisório, conforme os avisos das versões anteriores.

## Validação

A sintaxe Lua, o motor de regras e um mock da API do TTS foram executados localmente. O mock usa quatro assentos, verifica colisões geométricas entre quadrantes e lojas, testa a trilha, seleção, arraste/soltura e inventários. Isso não substitui a abertura no cliente real do Tabletop Simulator; rotação final, carregamento real dos CustomDeck e física de arraste ainda exigem teste em mesa.