# Testes locais do TBDb v0.5.12

Executar a partir da raiz do pacote:

```text
texlua Tests/check_syntax.lua Global.lua
texlua Tests/test_engine_v0511.lua Global.lua
texlua Tests/test_tts_mock_v0511.lua Global.lua
python Tests/validate_ui_xml_v0511.py Global.lua
python Tests/validate_ascii_icons_v0511.py Global.lua
texlua Tests/test_mat_v0512.lua Global.lua
texlua Tests/test_loja_trilha_v0512.lua Global.lua
```

`test_mat_v0512.lua` confere posição, tamanho e orientação dos tapetes contra os objetos nativos nos quatro assentos. Para gerar a prévia: `TBDB_DUMP=/tmp/dump.json texlua Tests/test_mat_v0512.lua Global.lua && python3 tools/gerar_previa.py /tmp/dump.json`.

O mock cobre quatro assentos, arraste para Campo e Cemitério, lojas, terrenos, mapas, 30 espaços de Campo, 36 casas de Trilha (PDF), loja de 6 torres com zona de queima e presença dos pictogramas ASCII nos marcadores físicos e na barra de ações.

O teste de iconografia verifica os 18 desenhos e garante que a tabela contém somente ASCII imprimível. Os testes não substituem sessão no cliente real do TTS.
- `texlua tests/test_sem_texturas_v0512.lua`: partida sem imagens de cartas (modo sem texturas), `TBDB_Teste4()` e volta das cartas texturizadas.
- `texlua tests/test_atlas800_v0512.lua`: Atlas800 (100 nomes, 12 folhas 10x7/10x3, CardID único, 10 sem arte viram bloco com o nome).
- `texlua tests/test_assentos_v0512.lua`: zonas de mão do TTS fora do lugar -> âncoras fixas em cruz, sem tapetes sobrepostos.

- `TBDB_ESC=2 texlua tests/test_loja_trilha_v0512.lua`: mesma bateria na escala padrao 2.0 (assentos a 27); sem a variavel roda na escala 1 (assentos a 16).
