from pathlib import Path
p = Path('d:/MULEKS/icemark_farmgate/farm_gate_app/lib/views/screens/registration_screen.dart')
text = p.read_text(encoding='utf-8').splitlines()
for i, line in enumerate(text, start=1):
    if 470 <= i <= 540:
        print(f'{i:4}: {line}')
