from pathlib import Path
p = Path('d:/MULEKS/icemark_farmgate/farm_gate_app/lib/views/screens/registration_screen.dart')
text = p.read_text(encoding='utf-8')
stack=[]
expected={'(':')','[':']','{':'}'}
for i,ch in enumerate(text, start=1):
    if ch in expected:
        stack.append((ch,i))
    elif ch in expected.values():
        if not stack:
            print('UNMATCHED CLOSING', ch, 'at', i)
            break
        last, pos = stack.pop()
        if expected[last] != ch:
            print('MISMATCH', last, 'at', pos, 'closed by', ch, 'at', i)
            break
else:
    if stack:
        print('UNMATCHED OPENING', stack[-1])
    else:
        print('BALANCED')

# Print the line containing the reported area
target_lines = set(range(480, 541))
lines = text.splitlines()
for i, line in enumerate(lines, start=1):
    if i in target_lines:
        print(f'{i:4}: {line}')
