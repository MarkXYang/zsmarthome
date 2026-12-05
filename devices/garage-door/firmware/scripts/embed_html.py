#!/usr/bin/env python3
"""Embeds ../web/index.html as a C string literal in .rodata (0 B SRAM)."""
import sys

src, dst = sys.argv[1], sys.argv[2]
html = open(src, "r", encoding="utf-8").read()
# Escape backslashes, double quotes, and newlines for a C string literal
esc = html.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
with open(dst, "w", encoding="utf-8") as f:
    f.write('#include <stddef.h>\n')
    f.write(f'static const char s_garage_web_html[] = "{esc}";\n')
    f.write('const char *garage_web_html(void) { return s_garage_web_html; }\n')
    f.write('size_t garage_web_html_len(void) { return sizeof(s_garage_web_html) - 1; }\n')
