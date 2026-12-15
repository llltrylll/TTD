# Testes locais do TBDb v0.5.9

Execute os comandos abaixo **a partir da raiz desta pasta do pacote**.

Com Lua/texlua instalado:

- `texlua Tests/check_syntax.lua Global.lua`
- `texlua Tests/test_engine_v059.lua Global.lua`
- `texlua Tests/test_tts_mock_v059.lua Global.lua`

Com Python 3:

- `python Tests/validate_ui_xml_v059.py Global.lua`

O mock verifica quatro assentos, colisões das zonas, as 25 faces de inimigos, o arraste para as lojas e inventários e os cinco botões de fase. Ele substitui a API do Tabletop Simulator e **não** equivale a uma sessão dentro do cliente TTS.