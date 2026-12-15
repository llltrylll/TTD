# TBDb — Modo normal v0.5.8

Esta revisão reorganiza a mesa e corrige interação/representação visual. A lógica de jogo continua separada da camada física do Tabletop Simulator.

## O que mudou

- **Trilha de inimigos:** as peças deixam de ser empilhadas na mesma coordenada quando vários inimigos entram na mesma casa lógica. Agora formam uma fila visual em linhas separadas; cada peça mostra `FILA`, casa lógica, movimento, armadura e `HP atual/máximo`.
- **Vida dinâmica:** inimigos são marcadores `BlockRectangle` com arte ASCII e texto atualizado pelo estado da partida. A face de um `CustomDeck` é uma imagem estática e não consegue, sozinha, atualizar HP depois de cada ataque.
- **Seleção de cartas:** clique em cartas da mão, loja, loja de mapas, inventário de mapas, loja de terrenos e inventário de terrenos para selecionar o alvo dos botões da HUD.
- **Orientação:** cartas e marcadores ficam paralelos à mesa. A rotação preserva apenas a direção horizontal do assento; inclinação e rotação lateral não são herdadas do transform da mão.
- **HUD:** grupos separados para fases, cartas/loja, recursos, mapas e habilidades. Foi incluído `FECHAR CAIXA`, além de `VISUAIS` para atualizar as texturas durante uma partida.
- **Terrenos/propriedades:** loja compartilhada, inventário individual, três espaços equipáveis por jogador, devolução ao inventário e renda passiva configurável.
- **Arte:** o restante das peças e marcadores usa ASCII Art. A imagem industrial/militar criada anteriormente foi aplicada à face de `Military Base`; as outras cartas continuam usando o sistema ASCII já existente.

## Instalação / atualização

1. Faça uma cópia do Global atual.
2. Extraia o ZIP.
3. No Tabletop Simulator, abra **Modding → Scripting → Global**.
4. Substitua o conteúdo inteiro pelo arquivo `Global_TBDb_normal_v0.5.8.lua`.
5. Clique em **Save & Play**.
6. Na primeira configuração, importe `Assets/TBDb_CardFaces_10x10_v0.5.8.png` e `Assets/TBDb_CardBack.png` no **Upload → Cloud Manager** e cole as URLs nos campos da configuração.
7. Clique em **INICIAR / APLICAR VISUAIS**.

### Atualizar uma partida existente da v0.5.7

1. Faça backup do save/mesa.
2. Substitua o Global pela versão 0.5.8 e clique em **Save & Play**.
3. Na HUD, clique em **VISUAIS**.
4. Envie a nova `TBDb_CardFaces_10x10_v0.5.8.png` ao Cloud Manager e cole a URL nova em **URL da folha de faces**.
5. A URL do verso pode permanecer a mesma; só reenvie `TBDb_CardBack.png` se ainda não tiver uma URL válida.
6. Clique em **APLICAR VISUAIS À PARTIDA**.

A aplicação das texturas recria as peças gráficas para que o `CustomDeck` receba a nova URL. Não chama `setup_normal` e não deve reiniciar o estado do jogo: moedas, turno, deck, mão, descarte, trilha e terrenos permanecem no estado serializado.

## Como usar a seleção e os botões

- Clique primeiro na carta física para selecioná-la; depois use o botão correspondente na HUD.
- Clique em um inimigo para selecioná-lo como alvo de torres Brutas/habilidades que exigem alvo.
- A Fase 3 resolve o dano das torres do campo. A peça do inimigo é redesenhada com o HP restante ou removida quando derrotada.
- `MOEDAS` gera a renda da Fase 4; `FECHAR CAIXA` fecha o financeiro; `MOVER` resolve a movimentação; `FINALIZAR` encerra o turno e recompõe a mão.
- O botão `TERRENOS` abre um painel próprio. `VOLTAR` retorna à HUD principal.

## Terrenos / propriedades

O PDF transcrito disponível não contém uma tabela de terrenos, catálogo, preço, quantidade de espaços ou regra de renda. Para não apresentar números inventados como regra oficial, o v0.5.8 entrega uma base configurável:

1. O administrador cadastra uma oferta na tela `TERRENOS` com nome, preço, renda por turno e descrição/efeito.
2. O jogador clica na oferta física da loja e usa `COMPRAR TERRENO`.
3. O terreno comprado passa ao inventário individual.
4. O jogador clica no terreno do inventário e usa `INSTALAR EM ESPAÇO LIVRE`.
5. `DEVOLVER ESPAÇO 1/2/3` devolve a propriedade ao inventário.
6. A renda passiva cadastrada é somada à renda das torres na Fase 4.

Os três espaços são uma configuração inicial provisória para tornar o sistema utilizável. Podem ser ajustados quando as regras definitivas dos terrenos forem estabelecidas. Nenhuma oferta vem pré-cadastrada.

Somente o administrador da mesa pode cadastrar novas ofertas. A compra/equipamento continuam sendo ações dos jogadores.

## Observação sobre o dano no Soldier lv1

No conjunto de dados atual, Soldier lv1 causa 4 de dano por ataque e realiza três ataques. Speed tem 3 HP: é eliminado no primeiro ataque, portanto não deve permanecer na fila com 2 HP. Em teste do motor, Slow com 16 HP recebeu os três ataques e terminou com 4 HP, confirmando que o HP é reduzido e persistido. A HUD/peça ASCII agora mostra o HP vigente; a imagem impressa da carta não é a fonte do estado dinâmico.

## Validação e limitações

- Sintaxe Lua: passou no parser local.
- Motor de regras: passou no teste de dano e persistência de HP, terrenos, renda, fechamento financeiro e devolução de espaços.
- Mock de TTS: passou nos testes de 15 inimigos na mesma casa lógica, posições visuais distintas, HP ASCII, seleção física de cartas, orientação plana, cadastro de terreno e troca de textura preservando estado.
- **Não foi possível executar o cliente real do Tabletop Simulator neste ambiente.** A simulação local valida chamadas e dados, mas não comprova a renderização real de cada objeto, escala ou UI no seu cliente. A primeira sessão deve confirmar especialmente a posição da trilha e a leitura dos rótulos na câmera usada na mesa.