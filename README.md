# TBDb — Tower Battles DB — Modo Normal v0.5.11

Esta revisão adiciona uma linguagem visual própria em ASCII Art para cada área física e para os controles de ação. Não usa imagens novas, emojis, fontes, bibliotecas ou pacotes externos.

## Iconografia ASCII

Os símbolos estão incorporados no `Global.lua`, então não há nada extra para importar no Cloud Manager.

| Zona / ação | Símbolo |
|---|---|
| Deck Principal | pilha de cartas `+--------+` |
| Cemitério / Descarte | lápide `RIP` |
| Deck de Inovação | livro aberto |
| Deck de Invocação | portal |
| Extras | duas cartas sobrepostas |
| Campo | torre / posição |
| Trilha | caminho com setas |
| Mapas | mapa dobrado |
| Terrenos | propriedade |
| Loja | balcão de mercado |
| Evoluir | marcador `UP` |
| +1 Moeda | moeda `$` |
| Comprar 1 | seta e dinheiro |
| Caveira | caveira estilizada |
| 2 Dano | marcador de ataque `!!!` |
| Inimigos | rosto hostil |
| Mão | cartas em pares |

A referência completa em texto está em `Docs/ASCII_ICONS_REFERENCE_v0.5.11.txt`.

## Aplicação

- Os cinco depósitos mostram desenho e nome dentro do marcador físico.
- Campo 3×10 e Trilha de 20 casas exibem pictogramas em seus cabeçalhos.
- Espaços vazios e inventários de mapas/terrenos usam seus símbolos correspondentes.
- A barra física possui cinco botões com ícones ASCII próprios.
- A HUD auxiliar repete os desenhos e descreve cada destino de arraste.
- Os cinco botões de fase usam `[!!!]`, `[$$]`, `[OK]`, `[>>>]` e `[END]`.

A folha de faces e o verso das cartas não foram modificados. Portanto, saves existentes conservam as URLs do CustomDeck; não é preciso reenviar imagens de cartas por causa desta revisão.

## Estrutura da mesa

Cada jogador mantém seu quadrante orientado para o assento, com Mão, barra de ações, cinco zonas de apoio, dois mapas, inventários, terreno ativo, Campo com 30 posições e Trilha com 20 casas. As lojas de torres, mapas e terrenos são compartilhadas no centro.

## Instalação

1. No Tabletop Simulator, abra **Modding → Scripting → Global**.
2. Faça backup do Global atual.
3. Substitua o conteúdo pelo arquivo `Global.lua` deste pacote.
4. Clique em **Save & Play**.
5. Não é necessário alterar as URLs de texturas de cartas.

## Testes

Executar da raiz do pacote:

- `texlua Tests/check_syntax.lua Global.lua`
- `texlua Tests/test_engine_v0511.lua Global.lua`
- `texlua Tests/test_tts_mock_v0511.lua Global.lua`
- `python Tests/validate_ui_xml_v0511.py Global.lua`
- `python Tests/validate_ascii_icons_v0511.py Global.lua`

Os testes verificam os cinco depósitos, ícones dos inventários e áreas, barra física, quatro orientações, Campo, Trilha, lojas, descarte e HUD. Os mocks não substituem a inspeção no cliente real do TTS; nenhuma sessão real foi executada nesta revisão.