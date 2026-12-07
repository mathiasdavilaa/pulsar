pragma Singleton

import QtQuick
import Quickshell

// The launcher's calculator: arithmetic typed in the search field.
//   evaluate("2 * (3 + 4)") → { value: 14, text: "14", expr: "2 * (3 + 4)" }, or null
// when the text isn't a sum (a bare number, a word, anything it can't read), so app
// names never turn into answers. Its own small parser, never eval().
// Understands + - * / ^ % (a percent sign after a number: 50% = 0.5) ! (factorial), × ÷, parentheses,
// implicit products (2pi, 3(4+1)), pi / π, e, and sqrt √ cbrt abs round floor ceil
// sin cos tan asin acos atan (radians) ln log (base 10) log2 exp.
Singleton {
    id: root

    readonly property var functions: ({
            sqrt: Math.sqrt, cbrt: Math.cbrt, abs: Math.abs, round: Math.round,
            floor: Math.floor, ceil: Math.ceil, sin: Math.sin, cos: Math.cos,
            tan: Math.tan, asin: Math.asin, acos: Math.acos, atan: Math.atan,
            ln: Math.log, log: Math.log10, log2: Math.log2, exp: Math.exp
        })
    readonly property var constants: ({ pi: Math.PI, "π": Math.PI, e: Math.E })

    function evaluate(input) {
        const src = String(input ?? "").trim();
        // something to compute: an operator or a function, not just a number
        if (src === "" || !/[-+*\/^%×÷√(!]|\d\s*(pi|π)|\b(sqrt|cbrt|abs|round|floor|ceil|sin|cos|tan|asin|acos|atan|ln|log|log2|exp)\b/.test(src))
            return null;
        if (!/\d|pi|π|\be\b/.test(src))
            return null;
        let tokens;
        try {
            tokens = tokenize(src);
        } catch (e) {
            return null;
        }
        const p = { t: tokens, i: 0 };
        let v;
        try {
            v = expression(p);
            if (p.i < p.t.length)
                return null;
        } catch (e) {
            return null;
        }
        if (typeof v !== "number" || !isFinite(v))
            return null;
        return { value: v, text: format(v), expr: src };
    }

    // a number as people read it: up to 12 significant digits, no float noise
    // (0.1 + 0.2 → 0.3), thousands grouped; very big or small ones in e-notation
    function format(v) {
        if (v === 0)
            return "0";
        const a = Math.abs(v);
        if (a >= 1e15 || a < 1e-9)
            return v.toExponential(6).replace(/\.?0+e/, "e");
        const s = String(Number(v.toPrecision(12)));
        const [int, frac] = s.split(".");
        const grouped = int.replace(/\B(?=(\d{3})+(?!\d))/g, ",");
        return frac ? grouped + "." + frac : grouped;
    }
    // the same number as plain text to paste: no grouping
    function plain(v) {
        return String(Number(v.toPrecision(12)));
    }

    function tokenize(s) {
        const out = [];
        let i = 0;
        while (i < s.length) {
            const c = s[i];
            if (/\s/.test(c)) {
                i++;
                continue;
            }
            const num = s.slice(i).match(/^(\d+(?:[.,]\d+)?|[.,]\d+)/);
            if (num) {
                out.push({ k: "num", v: Number(num[1].replace(",", ".")) });
                i += num[1].length;
                continue;
            }
            const word = s.slice(i).match(/^(π|[a-z]+\d?)/i);
            if (word) {
                const w = word[1].toLowerCase();
                if (functions[w] !== undefined)
                    out.push({ k: "fn", v: w });
                else if (constants[w] !== undefined)
                    out.push({ k: "num", v: constants[w] });
                else
                    throw "unknown word";
                i += word[1].length;
                continue;
            }
            const op = { "×": "*", "÷": "/", "√": "√" }[c] ?? c;
            if ("+-*/^%()√!".includes(op)) {
                out.push({ k: "op", v: op });
                i++;
                continue;
            }
            throw "unknown character";
        }
        return out;
    }

    // expression := term (("+" | "-") term)*
    function expression(p) {
        let v = term(p);
        while (peek(p, "+") || peek(p, "-")) {
            const op = p.t[p.i++].v;
            const r = term(p);
            v = op === "+" ? v + r : v - r;
        }
        return v;
    }
    // term := power (("*" | "/") power | power-starting-with-"(" / number / word)*
    function term(p) {
        let v = power(p);
        for (;;) {
            if (peek(p, "*") || peek(p, "/")) {
                const op = p.t[p.i++].v;
                const r = power(p);
                v = op === "*" ? v * r : v / r;
            } else if (p.i < p.t.length && (p.t[p.i].k === "num" || p.t[p.i].k === "fn" || peek(p, "(") || peek(p, "√"))) {
                v = v * power(p); // implicit product: 2pi, 3(4+1)
            } else {
                return v;
            }
        }
    }
    // power := unary ("^" power)?   (right-associative: 2^3^2 = 2^9)
    function power(p) {
        const base = unary(p);
        if (peek(p, "^")) {
            p.i++;
            return Math.pow(base, power(p));
        }
        return base;
    }
    // unary := ("-" | "+") unary | postfix
    function unary(p) {
        if (peek(p, "-")) {
            p.i++;
            return -unary(p);
        }
        if (peek(p, "+")) {
            p.i++;
            return unary(p);
        }
        return postfix(p);
    }
    // postfix := primary ("%" | "!")*
    function postfix(p) {
        let v = primary(p);
        for (;;) {
            if (peek(p, "%")) {
                p.i++;
                v = v / 100;
            } else if (peek(p, "!")) {
                p.i++;
                if (v < 0 || v > 170 || v !== Math.floor(v))
                    throw "no factorial";
                let f = 1;
                for (let k = 2; k <= v; k++)
                    f *= k;
                v = f;
            } else {
                return v;
            }
        }
    }
    // primary := number | "(" expression ")" | fn primary | "√" primary
    function primary(p) {
        const t = p.t[p.i];
        if (!t)
            throw "unexpected end";
        if (t.k === "num") {
            p.i++;
            return t.v;
        }
        if (t.k === "fn") {
            p.i++;
            return functions[t.v](unary(p));
        }
        if (t.k === "op" && t.v === "√") {
            p.i++;
            return Math.sqrt(unary(p));
        }
        if (t.k === "op" && t.v === "(") {
            p.i++;
            const v = expression(p);
            if (peek(p, ")"))
                p.i++; // a missing ")" at the end is forgiven: typing isn't done yet
            else if (p.i < p.t.length)
                throw "expected )";
            return v;
        }
        throw "unexpected token";
    }
    function peek(p, op) {
        const t = p.t[p.i];
        return t !== undefined && t.k === "op" && t.v === op;
    }
}
