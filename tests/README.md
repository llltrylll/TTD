# Testes locais do TBDb

Execute a partir da pasta raiz do pacote, com LuaTeX/texlua disponível:

- `texlua Tests/check_syntax.lua Global_TBDb_normal_v0.5.8.lua`
- `texlua Tests/test_engine_v058.lua Global_TBDb_normal_v0.5.8.lua`
- `texlua Tests/test_tts_mock_v058.lua Global_TBDb_normal_v0.5.8.lua`

O último arquivo simula funções da API do TTS para validar callbacks, posições e estado. Não substitui teste no cliente real do Tabletop Simulator.