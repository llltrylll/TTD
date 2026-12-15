# Testes locais do TBDb v0.5.11

Executar a partir da raiz do pacote:

```text
texlua Tests/check_syntax.lua Global.lua
texlua Tests/test_engine_v0511.lua Global.lua
texlua Tests/test_tts_mock_v0511.lua Global.lua
python Tests/validate_ui_xml_v0511.py Global.lua
python Tests/validate_ascii_icons_v0511.py Global.lua
```

O mock cobre quatro assentos, arraste para Campo e Cemitério, lojas, terrenos, mapas, 30 espaços de Campo, 20 casas de Trilha e presença dos pictogramas ASCII nos marcadores físicos e na barra de ações.

O teste de iconografia verifica os 18 desenhos e garante que a tabela contém somente ASCII imprimível. Os testes não substituem sessão no cliente real do TTS.