# Testes TBDb v0.5.10

Executar da raiz do pacote:

```text
texlua Tests/check_syntax.lua Global.lua
texlua Tests/test_engine_v0510.lua Global.lua
texlua Tests/test_tts_mock_v0510.lua Global.lua
python Tests/validate_ui_xml_v0510.py Global.lua
```

O mock simula quatro assentos com orientações diferentes. Verifica Campo 3×10, Trilha 20, os cinco depósitos, drop para o Cemitério e Campo, lojas centrais, mapas, terrenos, HUD auxiliar e faces de inimigo.

Esses testes não são uma sessão real do TTS.