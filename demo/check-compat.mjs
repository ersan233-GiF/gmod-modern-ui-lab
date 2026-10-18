// Static compatibility gate for the CEF 86 panel target.
// Scans demo/ui/*.html|css|js for CSS/JS features that Chromium 86 lacks,
// and for network or ES-module patterns forbidden by the asset:// protocol.
//
// Usage: node demo/check-compat.mjs
// Exit code 0 = clean, 1 = findings.

import { readFileSync, readdirSync, statSync } from 'node:fs'
import { dirname, join, extname } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const UI_DIR = join(HERE, 'ui')
const EXTS = ['.html', '.css', '.js']
function walk(dir) {
  const out = []
  for (const name of readdirSync(dir)) {
    const p = join(dir, name)
    const st = statSync(p)
    if (st.isDirectory()) out.push(...walk(p))
    else if (EXTS.includes(extname(name))) out.push(p)
  }
  return out
}
const files = walk(UI_DIR)

const RULES = [
  { id: 'css-color-mix', re: /\bcolor-mix\s*\(/g, note: 'color-mix() is Chromium 111+; not in CEF 86' },
  { id: 'css-is', re: /:is\s*\(/g, note: ':is() is Chromium 88+; not in CEF 86' },
  { id: 'css-where', re: /:where\s*\(/g, note: ':where() is Chromium 88+; not in CEF 86' },
  { id: 'css-has', re: /:has\s*\(/g, note: ':has() is Chromium 105+; not in CEF 86' },
  { id: 'css-container', re: /@container\b/g, note: '@container is Chromium 105+; not in CEF 86' },
  { id: 'css-aspect-ratio', re: /\baspect-ratio\s*:/g, note: 'aspect-ratio is Chromium 88+; not in CEF 86' },
  { id: 'css-inset', re: /(?:^|[;{\s])inset\s*:/gm, note: 'bare inset is Chromium 87+; use top/right/bottom/left' },
  { id: 'css-mask-image', re: /(?:^|[;{\s])mask-image\s*:/gm, note: 'bare mask-image is not in CEF 86; use -webkit-mask-image' },
  { id: 'css-webkit-backdrop', re: /-webkit-backdrop-filter/g, note: '-webkit-backdrop-filter is known broken in GMod CEF; use unprefixed' },
  { id: 'js-module-script', re: /<script[^>]+type\s*=\s*["']module["']/g, note: 'ES modules fail under asset://' },
  { id: 'js-import', re: /(?:^|[;\s])import\s*[({]/gm, note: 'ES module import fails under asset://' },
  { id: 'js-export', re: /(?:^|[;\s])export\s+(?:default|const|let|var|function|class|async)\b/gm, note: 'ES module export fails under asset://' },
  { id: 'js-fetch', re: /\bfetch\s*\(/g, note: 'fetch fails under asset://' },
  { id: 'js-xhr', re: /XMLHttpRequest/g, note: 'network XHR is banned by the asset:// constraint' },
  { id: 'js-at', re: /\.at\s*\(/g, note: 'Array.prototype.at is Chromium 92+; not in CEF 86' },
  { id: 'js-findlast', re: /\.findLast(?:Index)?\s*\(/g, note: 'findLast is Chromium 97+; not in CEF 86' },
  { id: 'js-object-hasown', re: /Object\.hasOwn\s*\(/g, note: 'Object.hasOwn is Chromium 93+; not in CEF 86' },
  { id: 'js-structured-clone', re: /structuredClone\s*\(/g, note: 'structuredClone is Chromium 98+; not in CEF 86' },
  { id: 'external-src', re: /(?:src|href)\s*=\s*["']https?:\/\//g, note: 'external CDN or resource is banned; asset:// has no network' }
]

const findings = []
const COMMENT_RE = /<!--[\s\S]*?-->|\/\*[\s\S]*?\*\/|\/\/[^\n]*/g
for (const file of files) {
  const src = readFileSync(file, 'utf8')
  // Comments must be ASCII English per the workspace comment rule.
  COMMENT_RE.lastIndex = 0
  let comment
  while ((comment = COMMENT_RE.exec(src)) !== null) {
    if (/[^\x00-\x7F]/.test(comment[0])) {
      const line = src.slice(0, comment.index).split('\n').length
      findings.push({ rule: 'ascii-comments', file: file.split(/[\\/]/).pop(), line, snippet: comment[0].slice(0, 60), note: 'comments must be ASCII English, no Chinese or emoji' })
    }
  }
  // Only a small frosted surface is allowed; full-screen backdrop-filter is banned.
  // Count declarations inside <style> blocks only: visible UI text may mention the property.
  const styleBlocks = src.match(/<style[^>]*>[\s\S]*?<\/style>/g) || []
  const cssText = styleBlocks.join('\n')
  const backdropCount = (cssText.match(/backdrop-filter\s*:/g) || []).length
  if (backdropCount > 1) {
    findings.push({ rule: 'backdrop-budget', file: file.split(/[\\/]/).pop(), line: 0, snippet: 'backdrop-filter x' + backdropCount + ' in CSS', note: 'at most one small frosted surface is allowed' })
  }
  // Motion budget: transitions may only animate transform, opacity or visibility.
  const allowedProps = new Set(['transform', 'opacity', 'visibility', 'none'])
  const transitionRe = /transition\s*:\s*([^;}]+)/g
  let transitionMatch
  while ((transitionMatch = transitionRe.exec(cssText || src)) !== null) {
    const parts = transitionMatch[1].split(',')
    for (const part of parts) {
      const prop = part.trim().split(/\s+/)[0]
      if (!prop || prop.indexOf('var(') === 0) { continue }
      if (!allowedProps.has(prop)) {
        const line = (cssText || src).slice(0, transitionMatch.index).split('\n').length
        findings.push({ rule: 'motion-budget', file: file.split(/[\\/]/).pop(), line, snippet: transitionMatch[0].slice(0, 60), note: 'transitions must animate transform, opacity or visibility only' })
      }
    }
  }
  for (const rule of RULES) {
    rule.re.lastIndex = 0
    let match
    while ((match = rule.re.exec(src)) !== null) {
      const line = src.slice(0, match.index).split('\n').length
      findings.push({ rule: rule.id, file: file.split(/[\\/]/).pop(), line, snippet: match[0].slice(0, 60), note: rule.note })
      if (match.index === rule.re.lastIndex) { rule.re.lastIndex += 1 }
    }
  }
}

const allowed = [
  'backdrop-filter unprefixed',
  'CSS custom properties',
  'flex gap',
  'conic-gradient',
  'minmax()/calc()/clamp()',
  'optional chaining (not required by this file)',
  'ResizeObserver',
  'Element.getAnimations()',
  'SVG <use href> sprite'
]

console.log('scanned files: ' + files.length + ' (' + files.map((f) => f.split(/[\\/]/).pop()).join(', ') + ')')
console.log('allowed feature set: ' + allowed.join('; '))
if (findings.length === 0) {
  console.log('PASS: no Chromium 86 incompatibilities and no network/module patterns found')
  process.exit(0)
}
console.error('FAIL: ' + findings.length + ' finding(s)')
for (const f of findings) {
  console.error('  [' + f.rule + '] ' + f.file + ':' + f.line + ' -> ' + f.snippet + ' (' + f.note + ')')
}
process.exit(1)