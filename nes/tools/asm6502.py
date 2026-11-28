#!/usr/bin/env python3
"""asm6502.py - a small self-contained 6502 assembler for NES projects.

Pure Python 3, no dependencies. It reads the ca65 subset used by these NES projects and
writes an iNES file laid out like the nrom.cfg linker config (NROM-256):

    HEADER    16 bytes
    PRG       32 KB at $8000: CODE, then RODATA, then VECTORS at $FFFA
    CHR       8 KB (segment CHARS)
    ZEROPAGE  RAM from $0000, OAM at $0200, BSS from $0300

Supported syntax:
    label:  @cheap:  :  (anonymous, referenced as :+ :++ :- :--)
    name = expression
    .segment "NAME"   .proc name / .endproc   .include "file"
    .byte  .addr  .lobytes  .hibytes  .res count[, fill]  .incbin "file"
    .ifdef NAME / .ifndef NAME / .else / .endif
    numbers $1F %0101 31 'A', operators + - * / & | ^ << >> ~ < > ( )

Address size works like ca65: a symbol that is defined earlier and lives in
zero page (or is a constant below 256) uses zero page addressing; a symbol
that is only defined further down uses absolute addressing.

usage: asm6502.py main.s out.nes [-l labels.txt] [-D NAME ...]
"""
import os
import re
import sys

OPCODES = {
    # name: {mode: opcode}
    'adc': dict(imm=0x69, zp=0x65, zpx=0x75, abs=0x6D, absx=0x7D, absy=0x79, indx=0x61, indy=0x71),
    'and': dict(imm=0x29, zp=0x25, zpx=0x35, abs=0x2D, absx=0x3D, absy=0x39, indx=0x21, indy=0x31),
    'asl': dict(acc=0x0A, zp=0x06, zpx=0x16, abs=0x0E, absx=0x1E),
    'bit': dict(zp=0x24, abs=0x2C),
    'bpl': dict(rel=0x10), 'bmi': dict(rel=0x30), 'bvc': dict(rel=0x50), 'bvs': dict(rel=0x70),
    'bcc': dict(rel=0x90), 'bcs': dict(rel=0xB0), 'bne': dict(rel=0xD0), 'beq': dict(rel=0xF0),
    'brk': dict(imp=0x00),
    'cmp': dict(imm=0xC9, zp=0xC5, zpx=0xD5, abs=0xCD, absx=0xDD, absy=0xD9, indx=0xC1, indy=0xD1),
    'cpx': dict(imm=0xE0, zp=0xE4, abs=0xEC),
    'cpy': dict(imm=0xC0, zp=0xC4, abs=0xCC),
    'dec': dict(zp=0xC6, zpx=0xD6, abs=0xCE, absx=0xDE),
    'eor': dict(imm=0x49, zp=0x45, zpx=0x55, abs=0x4D, absx=0x5D, absy=0x59, indx=0x41, indy=0x51),
    'clc': dict(imp=0x18), 'sec': dict(imp=0x38), 'cli': dict(imp=0x58), 'sei': dict(imp=0x78),
    'clv': dict(imp=0xB8), 'cld': dict(imp=0xD8), 'sed': dict(imp=0xF8),
    'inc': dict(zp=0xE6, zpx=0xF6, abs=0xEE, absx=0xFE),
    'jmp': dict(abs=0x4C, ind=0x6C),
    'jsr': dict(abs=0x20),
    'lda': dict(imm=0xA9, zp=0xA5, zpx=0xB5, abs=0xAD, absx=0xBD, absy=0xB9, indx=0xA1, indy=0xB1),
    'ldx': dict(imm=0xA2, zp=0xA6, zpy=0xB6, abs=0xAE, absy=0xBE),
    'ldy': dict(imm=0xA0, zp=0xA4, zpx=0xB4, abs=0xAC, absx=0xBC),
    'lsr': dict(acc=0x4A, zp=0x46, zpx=0x56, abs=0x4E, absx=0x5E),
    'nop': dict(imp=0xEA),
    'ora': dict(imm=0x09, zp=0x05, zpx=0x15, abs=0x0D, absx=0x1D, absy=0x19, indx=0x01, indy=0x11),
    'tax': dict(imp=0xAA), 'txa': dict(imp=0x8A), 'dex': dict(imp=0xCA), 'inx': dict(imp=0xE8),
    'tay': dict(imp=0xA8), 'tya': dict(imp=0x98), 'dey': dict(imp=0x88), 'iny': dict(imp=0xC8),
    'rol': dict(acc=0x2A, zp=0x26, zpx=0x36, abs=0x2E, absx=0x3E),
    'ror': dict(acc=0x6A, zp=0x66, zpx=0x76, abs=0x6E, absx=0x7E),
    'rti': dict(imp=0x40), 'rts': dict(imp=0x60),
    'sbc': dict(imm=0xE9, zp=0xE5, zpx=0xF5, abs=0xED, absx=0xFD, absy=0xF9, indx=0xE1, indy=0xF1),
    'sta': dict(zp=0x85, zpx=0x95, abs=0x8D, absx=0x9D, absy=0x99, indx=0x81, indy=0x91),
    'stx': dict(zp=0x86, zpy=0x96, abs=0x8E),
    'sty': dict(zp=0x84, zpx=0x94, abs=0x8C),
    'txs': dict(imp=0x9A), 'tsx': dict(imp=0xBA), 'pha': dict(imp=0x48), 'pla': dict(imp=0x68),
    'php': dict(imp=0x08), 'plp': dict(imp=0x28),
}
SIZE = dict(imp=1, acc=1, imm=2, zp=2, zpx=2, zpy=2, rel=2, indx=2, indy=2, abs=3, absx=3, absy=3, ind=3)

# where each segment goes: (memory area, start address or None = follow previous)
LAYOUT = [
    ('HEADER', 'header', 0x0000),
    ('ZEROPAGE', 'zp', 0x0000),
    ('OAM', 'ram', 0x0200),
    ('BSS', 'ram', 0x0300),
    ('CODE', 'prg', 0x8000),
    ('RODATA', 'prg', None),
    ('VECTORS', 'prg', 0xFFFA),
    ('CHARS', 'chr', 0x0000),
]
AREA_END = dict(header=0x10, zp=0x100, ram=0x800, prg=0x10000, chr=0x2000)


class AsmError(Exception):
    pass


# ------------------------------------------------------------------ expressions

TOKEN = re.compile(r"""\s*(?:
    (?P<num>\$[0-9A-Fa-f]+|%[01]+|[0-9]+)
  | (?P<chr>'(?:[^'\\]|\\.)')
  | (?P<anon>:[+]+|:-+)
  | (?P<name>@?[A-Za-z_][A-Za-z0-9_]*(?:::[A-Za-z_][A-Za-z0-9_]*)*)
  | (?P<op><<|>>|[-+*/&|^~<>()])
)""", re.X)


def tokenize(text):
    pos, out = 0, []
    text = text.rstrip()
    while pos < len(text):
        m = TOKEN.match(text, pos)
        if not m:
            raise AsmError('cannot read expression: %s' % text[pos:])
        pos = m.end()
        kind = m.lastgroup
        out.append((kind, m.group(kind)))
    return out


class Parser:
    """Recursive descent; precedence as in ca65:
    unary  >  * / & ^ << >>  >  + - |"""

    def __init__(self, tokens):
        self.t, self.i = tokens, 0

    def peek(self):
        return self.t[self.i] if self.i < len(self.t) else (None, None)

    def take(self):
        tok = self.peek()
        self.i += 1
        return tok

    def expr(self):
        node = self.term()
        while self.peek()[1] in ('+', '-', '|'):
            node = ('bin', self.take()[1], node, self.term())
        return node

    def term(self):
        node = self.unary()
        while self.peek()[1] in ('*', '/', '&', '^', '<<', '>>'):
            node = ('bin', self.take()[1], node, self.unary())
        return node

    def unary(self):
        kind, val = self.peek()
        if val in ('-', '+', '~', '<', '>'):
            self.take()
            return ('un', val, self.unary())
        if val == '(':
            self.take()
            node = self.expr()
            if self.take()[1] != ')':
                raise AsmError('missing )')
            return node
        self.take()
        if kind == 'num':
            if val[0] == '$':
                return ('num', int(val[1:], 16))
            if val[0] == '%':
                return ('num', int(val[1:], 2))
            return ('num', int(val))
        if kind == 'chr':
            return ('num', ord(val[1:-1].encode().decode('unicode_escape')))
        if kind == 'name':
            return ('sym', val)
        if kind == 'anon':
            return ('anon', val)
        raise AsmError('unexpected %r' % (val,))


def parse_expr(text):
    p = Parser(tokenize(text))
    node = p.expr()
    if p.i != len(p.t):
        raise AsmError('junk after expression: %s' % text)
    return node


def split_args(text):
    """split on commas outside quotes and parentheses"""
    out, cur, depth, quote = [], '', 0, None
    for ch in text:
        if quote:
            cur += ch
            if ch == quote:
                quote = None
        elif ch in '"\'':
            quote = ch
            cur += ch
        elif ch == '(':
            depth += 1
            cur += ch
        elif ch == ')':
            depth -= 1
            cur += ch
        elif ch == ',' and depth == 0:
            out.append(cur.strip())
            cur = ''
        else:
            cur += ch
    if cur.strip():
        out.append(cur.strip())
    return out


def strip_comment(line):
    quote = None
    for i, ch in enumerate(line):
        if quote:
            if ch == quote:
                quote = None
        elif ch in '"\'':
            # 'x' char literal or "string"
            quote = ch
        elif ch == ';':
            return line[:i]
    return line


# ------------------------------------------------------------------ assembler

class Symbol:
    def __init__(self, kind, seg=None, offset=0, expr=None, size='abs'):
        self.kind = kind        # 'label' or 'equ'
        self.seg = seg
        self.offset = offset
        self.expr = expr
        self.size = size        # 'zp' or 'abs'
        self.scope = None


class Assembler:
    def __init__(self, defines=()):
        self.defines = set(defines)

    # ---- source reading
    def read_lines(self, path):
        out = []
        self._read(path, out)
        return out

    def _read(self, path, out):
        base = os.path.dirname(path)
        for n, raw in enumerate(open(path, encoding='utf-8').read().split('\n'), 1):
            line = strip_comment(raw).strip()
            m = re.match(r'\.include\s+"([^"]+)"$', line, re.I)
            if m:
                self._read(os.path.join(base, m.group(1)), out)
                continue
            out.append((path, n, line, base))

    # ---- symbol scopes
    def scope_key(self, name):
        if name.startswith('@'):
            return ('@', self.cheap_owner, name)
        return (self.scope, name)

    def lookup(self, name, scope, cheap_owner, table):
        if name.startswith('@'):
            return table.get(('@', cheap_owner, name))
        if '::' in name:
            parts = name.split('::')
            return table.get((tuple(parts[:-1]), parts[-1]))
        s = scope
        while True:
            sym = table.get((s, name))
            if sym is not None:
                return sym
            if not s:
                return None
            s = s[:-1]

    def define(self, name, sym):
        key = self.scope_key(name)
        if self.pass_no == 1:
            if key in self.symbols:
                raise AsmError('%s defined twice' % name)
            self.symbols[key] = sym
        return key

    # ---- expression helpers
    def anon_target(self, ref):
        n = len(ref) - 1
        if ref[1] == '+':
            idx = self.anon_count + n - 1
        else:
            idx = self.anon_count - n
        if idx < 0 or (self.pass_no == 2 and idx >= len(self.anon_addr)):
            raise AsmError('no anonymous label for %s' % ref)
        return idx

    def value(self, node, need=True):
        """evaluate; returns None if unknown (pass 1) and need is False"""
        kind = node[0]
        if kind == 'num':
            return node[1]
        if kind == 'anon':
            idx = self.anon_target(node[1])
            if self.pass_no == 1:
                if need:
                    raise AsmError('anonymous label used as constant')
                return None
            return self.anon_addr[idx]
        if kind == 'sym':
            sym = self.lookup(node[1], self.scope, self.cheap_owner, self.symbols)
            if sym is None:
                if self.pass_no == 2 or need:
                    raise AsmError('unknown symbol %s' % node[1])
                return None
            return self.sym_value(sym, need)
        if kind == 'un':
            v = self.value(node[2], need)
            if v is None:
                return None
            op = node[1]
            return {'-': -v, '+': v, '~': ~v, '<': v & 0xFF, '>': (v >> 8) & 0xFF}[op]
        a = self.value(node[2], need)
        b = self.value(node[3], need)
        if a is None or b is None:
            return None
        op = node[1]
        if op == '+': return a + b
        if op == '-': return a - b
        if op == '*': return a * b
        if op == '/': return a // b
        if op == '&': return a & b
        if op == '|': return a | b
        if op == '^': return a ^ b
        if op == '<<': return a << b
        if op == '>>': return a >> b
        raise AsmError('bad operator %s' % op)

    def sym_value(self, sym, need):
        if sym.kind == 'label':
            base = self.seg_base.get(sym.seg)
            if base is None:
                if need:
                    raise AsmError('address not known yet')
                return None
            return base + sym.offset
        saved = self.scope, self.cheap_owner
        self.scope, self.cheap_owner = sym.scope
        try:
            return self.value(sym.expr, need)
        finally:
            self.scope, self.cheap_owner = saved

    def known_now(self, name):
        """symbol as it stood at this point of pass 1 (for address size)"""
        key = self.lookup(name, self.scope, self.cheap_owner, self.defined_keys)
        if key is None:
            return None
        return self.symbols[key]

    def addr_size(self, node):
        """'zp' or 'abs', decided the way ca65 decides it"""
        kind = node[0]
        if kind == 'num':
            return 'zp' if 0 <= node[1] <= 0xFF else 'abs'
        if kind == 'anon':
            return 'abs'
        if kind == 'sym':
            sym = self.known_now(node[1])
            return 'abs' if sym is None else sym.size
        if kind == 'un':
            if node[1] in '<>':
                return 'zp'
            return self.addr_size(node[2]) if self.const_or_none(node) is None else self.size_of_const(node)
        c = self.const_or_none(node)
        if c is not None:
            return self.size_of_const(node)
        a, b = self.addr_size(node[2]), self.addr_size(node[3])
        return 'abs' if 'abs' in (a, b) else 'zp'

    def size_of_const(self, node):
        v = self.const_or_none(node)
        return 'zp' if 0 <= v <= 0xFF else 'abs'

    def const_or_none(self, node):
        """value if the expression holds only constants known now"""
        kind = node[0]
        if kind == 'num':
            return node[1]
        if kind == 'anon':
            return None
        if kind == 'sym':
            sym = self.known_now(node[1])
            if sym is None or sym.kind == 'label' and sym.seg != 'ZEROPAGE':
                return None
            if sym.kind == 'label':
                return None
            saved = self.scope, self.cheap_owner
            self.scope, self.cheap_owner = sym.scope
            try:
                return self.const_or_none(sym.expr)
            finally:
                self.scope, self.cheap_owner = saved
        try:
            if self.pass_no == 1:
                saved_base = self.seg_base
                self.seg_base = {}
            return self.value(node, need=False) if self._all_const(node) else None
        finally:
            if self.pass_no == 1:
                self.seg_base = saved_base

    def _all_const(self, node):
        kind = node[0]
        if kind == 'num':
            return True
        if kind == 'anon':
            return False
        if kind == 'sym':
            return self.const_or_none(node) is not None
        if kind == 'un':
            return self._all_const(node[2])
        return self._all_const(node[2]) and self._all_const(node[3])

    # ---- output
    def emit(self, data):
        if self.pass_no == 2:
            self.seg_data[self.seg].extend(data)
        self.seg_size[self.seg] = self.seg_size.get(self.seg, 0) + len(data)

    def here(self):
        return self.seg_size.get(self.seg, 0)

    # ---- passes
    def run_pass(self, lines, pass_no):
        self.pass_no = pass_no
        self.seg = 'CODE'
        self.seg_size = {}
        self.scope = ()
        self.cheap_owner = None
        self.anon_count = 0
        self.defined_keys = {}
        self.cond = []          # stack of (active, else_seen)
        if pass_no == 1:
            self.symbols = {}
            self.anon_list = []  # (seg, offset)
            self.proc_count = 0
        self.proc_stack = []
        for path, n, line, base in lines:
            self.where = '%s:%d' % (path, n)
            try:
                self.line(line, base)
            except AsmError as e:
                raise AsmError('%s: %s' % (self.where, e))
            except (KeyError, ZeroDivisionError) as e:
                raise AsmError('%s: %s' % (self.where, e))
        if self.cond:
            raise AsmError('.ifdef without .endif')
        if self.proc_stack:
            raise AsmError('.proc %s without .endproc' % self.proc_stack[-1])

    def active(self):
        return all(c[0] for c in self.cond)

    def mark_defined(self, key):
        self.defined_keys[key] = key

    def line(self, line, base):
        if not line:
            return
        low = line.lower()
        # conditionals are handled even when inactive
        m = re.match(r'\.(ifdef|ifndef)\s+(\w+)$', line, re.I)
        if m:
            on = m.group(2) in self.defines
            if m.group(1).lower() == 'ifndef':
                on = not on
            self.cond.append([on, False])
            return
        if low == '.else':
            if not self.cond or self.cond[-1][1]:
                raise AsmError('.else without .ifdef')
            self.cond[-1] = [not self.cond[-1][0], True]
            return
        if low == '.endif':
            if not self.cond:
                raise AsmError('.endif without .ifdef')
            self.cond.pop()
            return
        if not self.active():
            return

        # labels at the start of the line
        while True:
            m = re.match(r'(@?[A-Za-z_]\w*):(?!:)\s*', line)
            if m and not re.match(r'[A-Za-z_]\w*\s*=', line):
                self.label(m.group(1))
                line = line[m.end():]
                continue
            m = re.match(r':(?![+\-:])\s*', line)
            if m:
                self.anon_label()
                line = line[m.end():]
                continue
            break
        if not line:
            return

        m = re.match(r'([A-Za-z_]\w*)\s*=\s*(.+)$', line)
        if m:
            self.equate(m.group(1), m.group(2))
            return
        if line[0] == '.':
            m = re.match(r'\.(\w+)\s*(.*)$', line)
            self.directive(m.group(1).lower(), m.group(2).strip(), base)
            return
        m = re.match(r'([A-Za-z]{3})\b\s*(.*)$', line)
        if not m or m.group(1).lower() not in OPCODES:
            raise AsmError('unknown instruction: %s' % line)
        self.instruction(m.group(1).lower(), m.group(2).strip())

    def label(self, name):
        if not name.startswith('@'):
            self.cheap_owner = (self.scope, name)
        sym = Symbol('label', self.seg, self.here(),
                     size='zp' if self.seg == 'ZEROPAGE' else 'abs')
        sym.scope = (self.scope, self.cheap_owner)
        key = self.define(name, sym)
        if self.pass_no == 2:
            self.symbols[key].offset = self.here()
            self.symbols[key].seg = self.seg
        self.mark_defined(key)

    def anon_label(self):
        if self.pass_no == 1:
            self.anon_list.append((self.seg, self.here()))
        self.anon_count += 1

    def equate(self, name, text):
        expr = parse_expr(text)
        if self.pass_no == 1:
            sym = Symbol('equ', expr=expr)
            sym.scope = (self.scope, self.cheap_owner)
            sym.size = self.addr_size(expr)
            key = self.define(name, sym)
        else:
            key = self.scope_key(name)
        self.mark_defined(key)

    def directive(self, d, args, base):
        if d == 'segment':
            m = re.match(r'"(\w+)"', args)
            if not m:
                raise AsmError('bad .segment')
            self.seg = m.group(1)
            if self.seg not in dict((s[0], 1) for s in LAYOUT):
                raise AsmError('unknown segment %s' % self.seg)
        elif d == 'proc':
            name = args.split()[0]
            self.label(name)
            self.proc_stack.append(name)
            self.scope = self.scope + (name,)
            self.cheap_owner = (self.scope, None)
        elif d == 'endproc':
            if not self.proc_stack:
                raise AsmError('.endproc without .proc')
            self.proc_stack.pop()
            self.scope = self.scope[:-1]
            self.cheap_owner = (self.scope, None)
        elif d == 'res':
            parts = split_args(args)
            count = self.value(parse_expr(parts[0]))
            fill = self.value(parse_expr(parts[1])) if len(parts) > 1 else 0
            self.emit(bytes([fill & 0xFF]) * count)
        elif d == 'byte' or d == 'byt':
            for a in split_args(args):
                if a.startswith('"'):
                    self.emit(a[1:-1].encode('ascii'))
                else:
                    self.emit(bytes([self.byte(a)]))
        elif d in ('addr', 'word'):
            for a in split_args(args):
                v = self.word(a)
                self.emit(bytes([v & 0xFF, v >> 8]))
        elif d in ('lobytes', 'hibytes'):
            for a in split_args(args):
                v = self.word(a)
                self.emit(bytes([v & 0xFF if d == 'lobytes' else (v >> 8) & 0xFF]))
        elif d == 'incbin':
            m = re.match(r'"([^"]+)"', args)
            self.emit(open(os.path.join(base, m.group(1)), 'rb').read())
        else:
            raise AsmError('unknown directive .%s' % d)

    def byte(self, text):
        if self.pass_no == 1:
            return 0
        v = self.value(parse_expr(text))
        if not -128 <= v <= 255:
            raise AsmError('byte out of range: %s = %d' % (text, v))
        return v & 0xFF

    def word(self, text):
        if self.pass_no == 1:
            return 0
        v = self.value(parse_expr(text))
        if not -32768 <= v <= 0xFFFF:
            raise AsmError('word out of range: %s' % text)
        return v & 0xFFFF

    def instruction(self, op, arg):
        modes = OPCODES[op]
        if not arg or arg.lower() == 'a':
            mode = 'acc' if 'acc' in modes else 'imp'
            if mode not in modes:
                raise AsmError('%s needs an operand' % op)
            self.emit(bytes([modes[mode]]))
            return
        if 'rel' in modes:
            expr = parse_expr(arg)
            off = 0
            if self.pass_no == 2:
                target = self.value(expr)
                off = target - (self.seg_base[self.seg] + self.here() + 2)
                if not -128 <= off <= 127:
                    raise AsmError('branch out of range (%d bytes)' % off)
            self.emit(bytes([modes['rel'], off & 0xFF]))
            return
        if arg.startswith('#'):
            mode, expr = 'imm', parse_expr(arg[1:])
        else:
            m = re.match(r'\((.*)\)\s*,\s*[yY]$', arg)
            m2 = re.match(r'\((.*),\s*[xX]\s*\)$', arg)
            m3 = re.match(r'(.*?)\s*,\s*([xXyY])$', arg)
            if m:
                mode, expr = 'indy', parse_expr(m.group(1))
            elif m2:
                mode, expr = 'indx', parse_expr(m2.group(1))
            elif m3:
                expr = parse_expr(m3.group(1))
                idx = m3.group(2).lower()
                zp = self.mode_size(expr, modes, 'zp' + idx)
                mode = ('zp' if zp else 'abs') + idx
            elif arg.startswith('(') and op == 'jmp' and self.whole_parens(arg):
                mode, expr = 'ind', parse_expr(arg[1:-1])
            else:
                expr = parse_expr(arg)
                mode = 'zp' if self.mode_size(expr, modes, 'zp') else 'abs'
        if mode not in modes:
            raise AsmError('%s has no %s mode' % (op, mode))
        n = SIZE[mode]
        if n == 1:
            data = [modes[mode]]
        elif n == 2:
            v = self.byte_operand(expr, mode)
            data = [modes[mode], v]
        else:
            v = self.value(expr) if self.pass_no == 2 else 0
            if self.pass_no == 2 and not 0 <= v <= 0xFFFF:
                raise AsmError('address out of range: %s' % arg)
            data = [modes[mode], v & 0xFF, v >> 8]
        self.emit(bytes(data))

    def whole_parens(self, arg):
        depth = 0
        for i, ch in enumerate(arg):
            depth += ch == '('
            depth -= ch == ')'
            if depth == 0 and i < len(arg) - 1:
                return False
        return True

    def mode_size(self, expr, modes, zp_mode):
        """True if the zero page form should be used"""
        if zp_mode not in modes:
            return False
        if self.pass_no == 1:
            zp = self.addr_size(expr) == 'zp'
            self.zp_choice.append(zp)
        else:
            zp = self.zp_choice[self.zp_index]
            self.zp_index += 1
        return zp

    def byte_operand(self, expr, mode):
        if self.pass_no == 1:
            return 0
        v = self.value(expr)
        if mode == 'imm':
            if not -128 <= v <= 255:
                raise AsmError('immediate out of range: %d' % v)
        elif not 0 <= v <= 255:
            raise AsmError('zero page address out of range: %d' % v)
        return v & 0xFF

    # ---- top level
    def assemble(self, path):
        lines = self.read_lines(path)
        self.seg_base = {}
        self.zp_choice = []
        self.run_pass(lines, 1)
        sizes = dict(self.seg_size)
        # place segments
        self.seg_base = {}
        area_pos = {}
        for name, area, start in LAYOUT:
            pos = start if start is not None else area_pos[area]
            if area in area_pos and pos < area_pos[area]:
                raise AsmError('segment %s overlaps the one before (PRG full by %d bytes)'
                               % (name, area_pos[area] - pos))
            self.seg_base[name] = pos
            area_pos[area] = pos + sizes.get(name, 0)
            if area_pos[area] > AREA_END[area]:
                raise AsmError('segment %s does not fit (%d bytes over)'
                               % (name, area_pos[area] - AREA_END[area]))
        self.anon_addr = [self.seg_base[s] + o for s, o in self.anon_list]
        self.seg_data = {name: bytearray() for name, _, _ in LAYOUT}
        self.zp_index = 0
        self.run_pass(lines, 2)
        self.sizes = sizes
        return self.image()

    def image(self):
        def area(name, size, fill):
            out = bytearray([fill]) * size
            for seg, a, start in LAYOUT:
                if a == name:
                    base = self.seg_base[seg] - (0x8000 if a == 'prg' else 0)
                    data = self.seg_data[seg]
                    out[base:base + len(data)] = data
            return out
        return bytes(area('header', 0x10, 0) + area('prg', 0x8000, 0xFF) + area('chr', 0x2000, 0))

    def labels(self):
        out = []
        for key, sym in self.symbols.items():
            if key[0] == '@' or sym.kind != 'label':
                continue
            scope, name = key
            out.append((self.seg_base[sym.seg] + sym.offset, '::'.join(scope + (name,)) if scope else name))
        out.sort()
        return ''.join('al %06X .%s\n' % (v, n) for v, n in out)

    def report(self):
        prg = sum(self.sizes.get(s, 0) for s in ('CODE', 'RODATA', 'VECTORS'))
        return ('PRG %d of 32768 bytes used (%d free), zero page %d of 256, RAM %d bytes'
                % (prg, 32768 - prg, self.sizes.get('ZEROPAGE', 0),
                   self.sizes.get('BSS', 0)))


def main(argv):
    args, defines, labels = [], [], None
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == '-D':
            defines.append(argv[i + 1])
            i += 1
        elif a.startswith('-D'):
            defines.append(a[2:])
        elif a == '-l':
            labels = argv[i + 1]
            i += 1
        else:
            args.append(a)
        i += 1
    if len(args) != 2:
        print(__doc__)
        return 1
    asm = Assembler(defines)
    try:
        rom = asm.assemble(args[0])
    except AsmError as e:
        print('error: %s' % e)
        return 1
    open(args[1], 'wb').write(rom)
    if labels:
        open(labels, 'w').write(asm.labels())
    print(asm.report())
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
